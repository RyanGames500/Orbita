// ============================================================
// REBOBINA - Sesion de rollback para 2 a 4 jugadores (v0.7)
// ============================================================
// Es la misma idea que RbSession (rb_session), pero con hasta 4 jugadores:
// 1 vs 1, 2 vs 2, todos contra todos (4) o cooperativo (2-4).
// RbSession sigue igual para el modo de 2 jugadores por UDP: NO se toco.
//
// Diferencias con RbSession:
//   - Cada paquete lleva quien lo manda (jugador 0..3) y se manda a TODOS.
//   - Se adivina el input de cada jugador que falte, por separado.
//   - Se rebobina si CUALQUIER jugador mando algo distinto a lo adivinado.
//   - Sincronia de tiempo: me comparo con cada jugador; si voy adelantado
//     respecto a cualquiera, espero un frame.
//   - El detector de desync compara mi checksum con el de cada jugador.
//   - Si cualquier jugador deja de mandar paquetes por RB_TIMEOUT_MS, la partida termina.
//
// El jugador 0 es el host: mide el ping con todos y dice cuando empezar.
//
// Uso:
//   session = new RbSessionMulti({
//       players : 4, local_player : 0..3, transport : ..., game : ...,
//       input_delay : 2, start_delay_ms : 600
//   });
//   repeat (clock.ticks()) session.update(mi_input);
//
// Verificado en una copia en JavaScript (misma logica, linea por linea):
//   2, 3 y 4 jugadores; lag de 0 a 120 ms con jitter; 10% de perdida (UDP);
//   un jugador que entra 3 s tarde; uno sin internet 5 s; una PC congelada 2 s;
//   y 4 jugadores reales conectados por el servidor Orbita. Cero desyncs falsos.
//   F9 y el bug de copia se detectan en el mismo frame en los 4.

#macro RB_MAX_PLAYERS 4
#macro RB_MAGIC_MULTI 21069   // firma distinta a la de 2 jugadores: no se mezclan

function RbSessionMulti(_cfg) constructor {
    num_players    = _cfg.players;
    local_player   = _cfg.local_player;
    is_host        = (local_player == 0);
    transport      = _cfg.transport;
    game           = _cfg.game;
    rb_game_check(game, RB_MAX_PLAYERS);
    if (num_players < 2 || num_players > RB_MAX_PLAYERS || num_players > game.players) {
        show_error("REBOBINA: players debe ser de 2 a " + string(min(RB_MAX_PLAYERS, game.players)), true);
    }
    input_delay    = _cfg.input_delay;     // los demas lo reciben del host
    // Retraso automatico: el host lo sube segun el ping (input_delay es el minimo)
    input_delay_max = variable_struct_exists(_cfg, "input_delay_max") ? _cfg.input_delay_max : input_delay;
    start_delay_ms = _cfg.start_delay_ms;

    pkt = buffer_create(256, buffer_grow, 1);

    // ---- Conexion y relojes ----
    estado = "conectando";     // conectando -> cuenta -> jugando | desconectado
    msg = "";
    silencio_ms = 0;           // cuanto lleva sin mandar nada el jugador mas callado
    quien_falta = -1;          // ese jugador (0..3)
    inestable = false;
    stat_cortes = 0;
    rb_reciente = 0;
    hello_last = 0;
    start_last = 0;
    start_at = -1;
    seed = 0;
    rtt_ms = 0;                // el ping MAS ALTO con cualquier jugador (para el icono)
    adv_smooth = 0;            // mi ventaja contra el jugador que mas me hace esperar (HUD)
    wait_cooldown = 0;

    // ---- Por jugador (indice = numero de jugador 0..3) ----
    peer_seen     = array_create(RB_MAX_PLAYERS, false);
    peer_started  = array_create(RB_MAX_PLAYERS, false);
    last_recv     = array_create(RB_MAX_PLAYERS, 0);
    rtt_p         = array_create(RB_MAX_PLAYERS, 0);   // ping con cada jugador
    ping_echo     = array_create(RB_MAX_PLAYERS, 0);
    ping_echo_at  = array_create(RB_MAX_PLAYERS, 0);
    remote_frame  = array_create(RB_MAX_PLAYERS, 0);
    remote_adv    = array_create(RB_MAX_PLAYERS, 0);   // ventaja de ese jugador sobre MI
    adv_p         = array_create(RB_MAX_PLAYERS, 0);   // mi ventaja sobre ese jugador
    ack_mine      = array_create(RB_MAX_PLAYERS, -1);  // hasta donde ese jugador tiene MIS inputs
    last_conf     = array_create(RB_MAX_PLAYERS, -1);  // ultimo input confirmado de cada uno
    rtt_samples = [];
    in_val = [];
    in_frame = [];
    used_val = [];
    chk_peer_f = [];
    chk_peer_v = [];
    // OJO: array_create(n, [..]) repetiria EL MISMO array. Por eso se crean uno por uno.
    for (var p = 0; p < RB_MAX_PLAYERS; p += 1) {
        rtt_samples[p] = [];
        in_val[p]   = array_create(RB_RING, 0);
        in_frame[p] = array_create(RB_RING, -1);
        used_val[p] = array_create(RB_RING, 0);
        chk_peer_f[p] = array_create(RB_CHK_RING, -1);
        chk_peer_v[p] = array_create(RB_CHK_RING, 0);
    }
    remote_last = -1;          // el MENOR confirmado entre todos (lo usa el HUD)

    // ---- Simulacion ----
    state = undefined;
    frame = 0;
    step_inputs = array_create(num_players, 0);
    ring_states = [];
    ring_frame = array_create(RB_RING, -1);
    rollback_pending = -1;

    // ---- Detector de desync ----
    chk_mine_f = array_create(RB_CHK_RING, -1);
    chk_mine_v = array_create(RB_CHK_RING, 0);
    chk_next = 1;
    chk_ok_upto = 0;
    desync_frame = -1;
    desync_player = -1;        // con quien no coincidio
    desync_file = "";
    bug_frame = -1;

    // ---- Estadisticas ----
    stat_rollbacks = 0;
    stat_last_rb = 0;
    stat_max_rb = 0;
    stat_resim = 0;
    stat_stall_pred = 0;
    stat_waits = 0;

    // _p es otro jugador de esta partida?
    static is_remote = function(_p) {
        return (_p >= 0 && _p < num_players && _p != local_player);
    }

    static min_remote_last = function() {
        var _m = 1000000000;
        for (var p = 0; p < num_players; p += 1) {
            if (p != local_player && last_conf[p] < _m) _m = last_conf[p];
        }
        return _m;
    }

    // =========================================================
    // BUCLE PRINCIPAL (una vez por tick de 60 fps)
    // =========================================================
    static update = function(_local_input) {
        transport.update();
        var _msgs = transport.poll();
        for (var i = 0; i < array_length(_msgs); i += 1) {
            var _b = buffer_base64_decode(_msgs[i]);
            handle_packet(_b);
            buffer_delete(_b);
        }

        if (estado == "desconectado") return;
        var _now = current_time;
        var _sil = 0;
        var _who = -1;
        for (var p = 0; p < num_players; p += 1) {
            if (p == local_player) continue;
            var _s = _now - last_recv[p];
            if (_s > _sil) { _sil = _s; _who = p; }
        }
        silencio_ms = _sil;
        quien_falta = _who;
        var _antes = inestable;
        inestable = (estado != "conectando" && _sil > RB_WARN_MS);
        if (inestable && !_antes) stat_cortes += 1;
        rb_reciente *= 0.99;
        if (estado != "conectando" && _sil > RB_TIMEOUT_MS) {
            estado = "desconectado";
            msg = "J" + string(_who + 1) + " sin paquetes por " + string(RB_TIMEOUT_MS) + " ms";
            return;
        }
        if (estado == "conectando") {
            update_handshake();
            return;
        }
        // El host repite START hasta que TODOS empiecen a mandar inputs
        if (is_host && _now - start_last >= 50) {
            var _todos = true;
            for (var q = 1; q < num_players; q += 1) if (!peer_started[q]) _todos = false;
            if (!_todos) {
                start_last = _now;
                send_start();
            }
        }
        if (estado == "cuenta") {
            if (_now - hello_last >= 100) {
                hello_last = _now;
                send_hello();
            }
            if (_now < start_at) return;
            begin_game();
        }

        // ---- jugando ----
        do_rollback();
        if (decide_advance()) {
            var _fin = frame + input_delay;
            set_input(local_player, _fin, _local_input);
            last_conf[local_player] = _fin;
            simulate_frame(frame);
            frame += 1;
        }
        update_checksums();
        send_input();
        remote_last = min_remote_last();
    }

    // =========================================================
    // CONEXION
    // =========================================================
    static update_handshake = function() {
        if (current_time - hello_last >= 100) {
            hello_last = current_time;
            send_hello();
        }
        // El host empieza cuando ya vio a todos y midio el ping con cada uno
        if (is_host && start_at < 0) {
            var _listo = true;
            for (var p = 1; p < num_players; p += 1) {
                if (!peer_seen[p] || array_length(rtt_samples[p]) < 5) _listo = false;
            }
            if (_listo) {
                // Retraso segun el ping (como los juegos de pelea con rollback): el retraso
                // tapa mas o menos la mitad del viaje de ida y el rollback corrige el resto.
                // Asi los saltos son chiquitos y el control sigue sintiendose rapido.
                if (input_delay_max > input_delay) {
                    var _peor = 0;
                    for (var p5 = 1; p5 < num_players; p5 += 1) _peor = max(_peor, rtt_p[p5]);
                    var _ida_frames = (_peor / 2) / (1000 / 60);
                    input_delay = clamp(round(_ida_frames / 2), input_delay, input_delay_max);
                }
                start_at = current_time + start_delay_ms;
                seed = irandom_range(1, 2000000000);
                estado = "cuenta";
            }
        }
    }

    static rtt_add_sample = function(_p, _s) {
        if (_s < 0) return;
        array_push(rtt_samples[_p], _s);
        if (array_length(rtt_samples[_p]) > 16) array_delete(rtt_samples[_p], 0, 1);
        var _n = array_length(rtt_samples[_p]);
        var _c = array_create(_n, 0);
        array_copy(_c, 0, rtt_samples[_p], 0, _n);
        array_sort(_c, true);
        rtt_p[_p] = _c[_n div 2];          // mediana: ignora picos raros
        var _mx = 0;
        for (var q = 0; q < num_players; q += 1) {
            if (q != local_player && rtt_p[q] > _mx) _mx = rtt_p[q];
        }
        rtt_ms = _mx;
    }

    static begin_game = function() {
        // create recibe tambien cuantos juegan (un juego de 4 se puede jugar entre 2 o 3)
        state = game.create(seed, num_players);
        ring_states = array_create(RB_RING, undefined);
        for (var i = 0; i < RB_RING; i += 1) {
            ring_states[i] = game.create(0, num_players);
            ring_frame[i] = -1;
            for (var p = 0; p < RB_MAX_PLAYERS; p += 1) in_frame[p][i] = -1;
        }
        for (var j = 0; j < RB_CHK_RING; j += 1) {
            chk_mine_f[j] = -1;
            for (var p2 = 0; p2 < RB_MAX_PLAYERS; p2 += 1) chk_peer_f[p2][j] = -1;
        }
        frame = 0;
        for (var f = 0; f < input_delay; f += 1) {
            for (var p3 = 0; p3 < num_players; p3 += 1) set_input(p3, f, 0);
        }
        for (var p4 = 0; p4 < num_players; p4 += 1) {
            last_conf[p4] = input_delay - 1;
            ack_mine[p4] = input_delay - 1;
            last_recv[p4] = current_time;
        }
        remote_last = input_delay - 1;
        rollback_pending = -1;
        chk_next = 1;
        estado = "jugando";
    }

    // =========================================================
    // INPUTS
    // =========================================================
    static set_input = function(_p, _f, _v) {
        var _idx = _f mod RB_RING;
        in_val[_p][_idx] = _v;
        in_frame[_p][_idx] = _f;
    }

    // Input real si lo tenemos; si no, PREDICCION = repetir el ultimo confirmado de ese jugador
    static input_for = function(_p, _f) {
        var _idx = _f mod RB_RING;
        if (in_frame[_p][_idx] == _f) return in_val[_p][_idx];
        var _last = last_conf[_p];
        if (_last < 0) return 0;
        return in_val[_p][_last mod RB_RING];
    }

    // =========================================================
    // SIMULAR, GUARDAR Y REBOBINAR
    // =========================================================
    static simulate_frame = function(_f) {
        var _idx = _f mod RB_RING;
        game.copy_into(ring_states[_idx], state);   // guardar ANTES de simular
        ring_frame[_idx] = _f;
        for (var p = 0; p < num_players; p += 1) {
            var _v = input_for(p, _f);
            used_val[p][_idx] = _v;
            step_inputs[p] = _v;
        }
        game.step(state, step_inputs);
        if (_f == bug_frame && !is_undefined(game[$ "corrupt"])) game.corrupt(state);
    }

    static do_rollback = function() {
        if (rollback_pending < 0) return;
        var _to = rollback_pending;
        rollback_pending = -1;
        if (_to >= frame) return;
        var _idx = _to mod RB_RING;
        if (ring_frame[_idx] != _to) {
            msg = "ERROR: no hay estado guardado del frame " + string(_to);
            return;
        }
        game.copy_into(state, ring_states[_idx]);   // CARGAR
        var _len = frame - _to;
        for (var f = _to; f < frame; f += 1) {
            simulate_frame(f);                        // RE-SIMULAR
        }
        stat_rollbacks += 1;
        stat_last_rb = _len;
        stat_resim += _len;
        if (_len > stat_max_rb) stat_max_rb = _len;
        if (_len > rb_reciente) rb_reciente = _len;
    }

    static decide_advance = function() {
        // 1) No adivinar mas de RB_MAX_PRED frames de NINGUN jugador
        if (frame - min_remote_last() > RB_MAX_PRED) {
            stat_stall_pred += 1;
            return false;
        }
        // 2) Sincronia: si voy adelantado respecto a CUALQUIER jugador, espero 1 frame
        var _peor = -1000000;
        var _mi_peor = 0;
        for (var p = 0; p < num_players; p += 1) {
            if (p == local_player) continue;
            var _rtt_frames = rtt_p[p] * 60 / 1000;
            var _adv = frame - (remote_frame[p] + _rtt_frames / 2);
            adv_p[p] = adv_p[p] * 0.9 + _adv * 0.1;
            var _d = adv_p[p] - remote_adv[p];
            if (_d > _peor) { _peor = _d; _mi_peor = adv_p[p]; }
        }
        adv_smooth = _mi_peor;
        if (wait_cooldown > 0) {
            wait_cooldown -= 1;
            return true;
        }
        if (_peor >= 2) {
            wait_cooldown = 30;
            stat_waits += 1;
            return false;
        }
        return true;
    }

    // =========================================================
    // DETECTOR DE DESYNC
    // =========================================================
    static update_checksums = function() {
        var _conf = min_remote_last();
        while (chk_next <= frame && chk_next - 1 <= _conf) {
            var _st = state;
            if (chk_next < frame) {
                var _idx = chk_next mod RB_RING;
                if (ring_frame[_idx] != chk_next) {
                    chk_next += 1;
                    continue;
                }
                _st = ring_states[_idx];
            }
            chk_store_mine(chk_next, game.checksum(_st));
            chk_next += 1;
        }
    }

    static chk_store_mine = function(_f, _v) {
        var _i = _f mod RB_CHK_RING;
        chk_mine_f[_i] = _f;
        chk_mine_v[_i] = _v;
        for (var p = 0; p < num_players; p += 1) {
            if (p != local_player) chk_compare(p, _f);
        }
    }

    static chk_store_peer = function(_p, _f, _v) {
        var _i = _f mod RB_CHK_RING;
        chk_peer_f[_p][_i] = _f;
        chk_peer_v[_p][_i] = _v;
        chk_compare(_p, _f);
    }

    static chk_compare = function(_p, _f) {
        var _i = _f mod RB_CHK_RING;
        if (chk_mine_f[_i] != _f || chk_peer_f[_p][_i] != _f) return;
        if (chk_mine_v[_i] == chk_peer_v[_p][_i]) {
            if (_f > chk_ok_upto) chk_ok_upto = _f;
            return;
        }
        if (desync_frame < 0 || _f < desync_frame) {
            desync_frame = _f;
            desync_player = _p;
            dump_desync(_f, _p, chk_mine_v[_i], chk_peer_v[_p][_i]);
        }
    }

    static dump_desync = function(_f, _p, _mine, _peer) {
        var _txt = "DESYNC detectado en frame " + string(_f) + " (yo soy J" + string(local_player + 1)
            + ", no coincido con J" + string(_p + 1) + ")\n";
        _txt += "mi checksum=" + string(_mine) + "  checksum de J" + string(_p + 1) + "=" + string(_peer) + "\n\n";
        _txt += "Mi estado en ese frame:\n";
        var _idx = _f mod RB_RING;
        if (_f == frame) _txt += game.describe(state);
        else if (ring_frame[_idx] == _f) _txt += game.describe(ring_states[_idx]);
        else _txt += "(ya no esta en el buffer)\n";
        _txt += "\nCompara este archivo con el de la otra maquina: el campo distinto es la pista.\n";

        desync_file = "desync_f" + string(_f) + "_j" + string(local_player + 1) + ".txt";
        var _fh = file_text_open_write(desync_file);
        if (_fh >= 0) {
            file_text_write_string(_fh, _txt);
            file_text_close(_fh);
        }
        show_debug_message("[REBOBINA] " + _txt);
    }

    // =========================================================
    // PAQUETES: ENVIAR (cada paquete va a TODOS los demas)
    // =========================================================
    static begin_packet = function(_type) {
        buffer_seek(pkt, buffer_seek_start, 0);
        buffer_write(pkt, buffer_u16, RB_MAGIC_MULTI);
        buffer_write(pkt, buffer_u8, _type);
        buffer_write(pkt, buffer_u8, local_player);   // quien lo manda
    }

    static send_hello = function() {
        begin_packet(RB_PKT_HELLO);
        buffer_write(pkt, buffer_u32, current_time);
        transport.send(pkt, buffer_tell(pkt));
    }

    // Le contesta el hola a UN jugador (los demas lo ignoran)
    static send_pong = function(_to, _echo) {
        begin_packet(RB_PKT_PONG);
        buffer_write(pkt, buffer_u8, _to);
        buffer_write(pkt, buffer_u32, _echo);
        transport.send(pkt, buffer_tell(pkt));
    }

    static send_start = function() {
        begin_packet(RB_PKT_START);
        buffer_write(pkt, buffer_s32, start_at - current_time);
        buffer_write(pkt, buffer_u32, seed);
        buffer_write(pkt, buffer_u8, input_delay);
        buffer_write(pkt, buffer_u8, num_players);
        transport.send(pkt, buffer_tell(pkt));
    }

    // Formato INPUT:
    //   u16 magic, u8 tipo, u8 yo, s32 mi_frame, u32 hora,
    //   por cada jugador q (0..num_players-1): u32 eco, u16 espera_ms, s32 ack, s16 ventaja*10
    //   s32 primer_frame, u8 cantidad, [u8 input]*cantidad, u8 nchk, [s32 frame, u32 chk]*nchk
    static send_input = function() {
        var _now = current_time;
        var _mine = last_conf[local_player];
        // reenviamos todo lo que el jugador mas atrasado no confirmo (redundancia)
        var _from = _mine + 1;
        for (var q = 0; q < num_players; q += 1) {
            if (q != local_player && ack_mine[q] + 1 < _from) _from = ack_mine[q] + 1;
        }
        if (_from < _mine - 63) _from = _mine - 63;
        var _count = clamp(_mine - _from + 1, 0, 64);

        begin_packet(RB_PKT_INPUT);
        buffer_write(pkt, buffer_s32, frame);
        buffer_write(pkt, buffer_u32, _now);
        for (var q2 = 0; q2 < num_players; q2 += 1) {
            if (q2 == local_player) {
                buffer_write(pkt, buffer_u32, 0);
                buffer_write(pkt, buffer_u16, 0);
                buffer_write(pkt, buffer_s32, -1);
                buffer_write(pkt, buffer_s16, 0);
                continue;
            }
            buffer_write(pkt, buffer_u32, ping_echo[q2]);
            buffer_write(pkt, buffer_u16, clamp(_now - ping_echo_at[q2], 0, 65535));
            buffer_write(pkt, buffer_s32, last_conf[q2]);
            buffer_write(pkt, buffer_s16, clamp(round(adv_p[q2] * 10), -32000, 32000));
        }
        buffer_write(pkt, buffer_s32, _from);
        buffer_write(pkt, buffer_u8, _count);
        for (var k = 0; k < _count; k += 1) {
            buffer_write(pkt, buffer_u8, in_val[local_player][(_from + k) mod RB_RING]);
        }

        var _list = [];
        for (var f = max(1, chk_next - 8); f < chk_next; f += 1) {
            if (chk_mine_f[f mod RB_CHK_RING] == f) array_push(_list, f);
        }
        buffer_write(pkt, buffer_u8, array_length(_list));
        for (var j = 0; j < array_length(_list); j += 1) {
            buffer_write(pkt, buffer_s32, _list[j]);
            buffer_write(pkt, buffer_u32, chk_mine_v[_list[j] mod RB_CHK_RING]);
        }
        transport.send(pkt, buffer_tell(pkt));
    }

    // =========================================================
    // PAQUETES: RECIBIR
    // =========================================================
    static handle_packet = function(_b) {
        var _size = buffer_get_size(_b);
        if (_size < 4) return;
        buffer_seek(_b, buffer_seek_start, 0);
        if (buffer_read(_b, buffer_u16) != RB_MAGIC_MULTI) return;
        var _type = buffer_read(_b, buffer_u8);
        var _from = buffer_read(_b, buffer_u8);
        if (!is_remote(_from)) return;
        last_recv[_from] = current_time;
        peer_seen[_from] = true;

        if (_type == RB_PKT_HELLO) {
            if (_size < 8) return;
            send_pong(_from, buffer_read(_b, buffer_u32));
        } else if (_type == RB_PKT_PONG) {
            if (_size < 9) return;
            var _to = buffer_read(_b, buffer_u8);
            var _echo = buffer_read(_b, buffer_u32);
            if (_to == local_player) rtt_add_sample(_from, current_time - _echo);
        } else if (_type == RB_PKT_START) {
            if (_size < 14) return;
            var _remaining = buffer_read(_b, buffer_s32);
            var _seed = buffer_read(_b, buffer_u32);
            var _delay = buffer_read(_b, buffer_u8);
            var _np = buffer_read(_b, buffer_u8);
            if (_from != 0 || is_host || start_at >= 0) return;
            if (_np != num_players) {
                estado = "desconectado";
                msg = "El host espera " + string(_np) + " jugadores y yo " + string(num_players);
                return;
            }
            start_at = current_time + _remaining - rtt_p[0] / 2;
            seed = _seed;
            input_delay = _delay;
            estado = "cuenta";
        } else if (_type == RB_PKT_INPUT) {
            read_input_packet(_b, _size, _from);
        }
    }

    static read_input_packet = function(_b, _size, _from) {
        var _head = 4 + 4 + 4 + num_players * 12 + 4 + 1;
        if (_size < _head) return;
        var _rf = buffer_read(_b, buffer_s32);
        var _t  = buffer_read(_b, buffer_u32);
        var _echo = 0, _hold = 0, _ack = -1, _adv = 0;
        for (var q = 0; q < num_players; q += 1) {
            var _e = buffer_read(_b, buffer_u32);
            var _h = buffer_read(_b, buffer_u16);
            var _a = buffer_read(_b, buffer_s32);
            var _d = buffer_read(_b, buffer_s16);
            if (q == local_player) { _echo = _e; _hold = _h; _ack = _a; _adv = _d; }
        }
        var _start = buffer_read(_b, buffer_s32);
        var _count = buffer_read(_b, buffer_u8);
        if (_size < _head + _count + 1) return;
        if (estado != "jugando") return;   // aun no empezamos: los volvera a mandar

        peer_started[_from] = true;
        if (_rf > remote_frame[_from]) remote_frame[_from] = _rf;
        remote_adv[_from] = _adv / 10;
        if (_ack > ack_mine[_from]) ack_mine[_from] = _ack;
        ping_echo[_from] = _t;
        ping_echo_at[_from] = current_time;
        if (_echo > 0) rtt_add_sample(_from, current_time - _echo - _hold);

        for (var k = 0; k < _count; k += 1) {
            var _v = buffer_read(_b, buffer_u8);
            var _f = _start + k;
            if (_f != last_conf[_from] + 1) continue;   // repetido o con hueco: ignorar
            set_input(_from, _f, _v);
            last_conf[_from] = _f;
            if (_f < frame && used_val[_from][_f mod RB_RING] != _v) {
                if (rollback_pending < 0 || _f < rollback_pending) rollback_pending = _f;
            }
        }

        var _n = buffer_read(_b, buffer_u8);
        if (_size < _head + _count + 1 + _n * 8) return;
        for (var j = 0; j < _n; j += 1) {
            var _cf = buffer_read(_b, buffer_s32);
            var _cv = buffer_read(_b, buffer_u32);
            chk_store_peer(_from, _cf, _cv);
        }
    }

    // Calidad para el icono de senal: 0 buena, 1 regular, 2 mala
    static calidad = function() {
        if (silencio_ms > 500 || rtt_ms > 200 || rb_reciente >= 6) return 2;
        if (rtt_ms > 100 || rb_reciente >= 4) return 1;
        return 0;
    }

    // Ping con un jugador en especifico (para mostrarlo al lado de su nombre)
    static ping_de = function(_p) {
        if (!is_remote(_p)) return 0;
        return rtt_p[_p];
    }

    // Avisar que un jugador se salio de la sala (por ejemplo, con ORB_EV_LEFT)
    static player_left = function(_p) {
        if (!is_remote(_p) || estado == "desconectado") return;
        estado = "desconectado";
        quien_falta = _p;
        msg = "J" + string(_p + 1) + " se salio de la partida";
    }

    static inject_bug = function() {
        bug_frame = frame + 1;
    }

    static destroy = function() {
        if (buffer_exists(pkt)) buffer_delete(pkt);
        transport.destroy();
    }
}
