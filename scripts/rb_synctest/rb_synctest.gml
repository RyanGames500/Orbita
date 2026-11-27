// ============================================================
// REBOBINA - Modo SYNCTEST (idea tomada de GGPO)
// ============================================================
// Prueba tu juego SIN red y SIN otra persona.
// Cada frame hace esto:
//   1. Simula normal y anota el checksum.
//   2. Rebobina "dist" frames (carga un estado guardado).
//   3. Re-simula esos frames con los mismos inputs.
//   4. Compara: el checksum debe ser IDENTICO.
//
// Si no lo es, tu juego tiene un problema que rompera el rollback en linea:
//   - un campo que no copias en copy_into (el error mas comun),
//   - algo no determinista (random sin semilla, current_time, etc.).
// Y te dice en que frame paso, sin esperar a probar en red.

function RbSyncTest(_game, _dist) constructor {
    game = _game;
    rb_game_check(game, RB_MAX_PLAYERS);
    dist = clamp(_dist, 1, RB_MAX_PRED);

    state = game.create(12345, game.players);
    tmp = game.create(0, game.players);
    ring = array_create(RB_RING, undefined);
    ring_frame = array_create(RB_RING, -1);
    in_hist = array_create(RB_RING, undefined);
    for (var i = 0; i < RB_RING; i += 1) {
        ring[i] = game.create(0, game.players);
        in_hist[i] = array_create(game.players, 0);   // un input por jugador (2 a 4)
    }
    frame = 0;
    tested = 0;
    fail_frame = -1;
    fail_file = "";

    static simulate = function(_f) {
        var _idx = _f mod RB_RING;
        game.copy_into(ring[_idx], state);   // guardar, igual que la sesion real
        ring_frame[_idx] = _f;
        game.step(state, in_hist[_idx]);
    }

    static update = function(_ins) {
        var _idx = frame mod RB_RING;
        for (var p = 0; p < game.players; p += 1) in_hist[_idx][p] = _ins[p];
        simulate(frame);
        frame += 1;

        if (fail_frame >= 0 || frame <= dist) return;

        var _c1 = game.checksum(state);
        game.copy_into(tmp, state);               // guardamos el resultado "normal"

        var _from = frame - dist;
        game.copy_into(state, ring[_from mod RB_RING]);   // REBOBINAR
        for (var f = _from; f < frame; f += 1) {
            simulate(f);                                   // RE-SIMULAR
        }
        tested += 1;

        var _c2 = game.checksum(state);
        if (_c1 != _c2) {
            fail_frame = frame;
            dump(_c1, _c2);
        }
    }

    static dump = function(_c1, _c2) {
        var _txt = "SYNCTEST FALLO en frame " + string(fail_frame)
            + " (rebobinando " + string(dist) + " frames)\n\n";
        _txt += "Simulado normal (checksum " + string(_c1) + "):\n" + game.describe(tmp) + "\n";
        _txt += "Despues de rebobinar y re-simular (checksum " + string(_c2) + "):\n" + game.describe(state) + "\n";
        _txt += "El campo distinto es el sospechoso: revisa que este en copy_into\n";
        _txt += "y que nada en step use random, current_time o algo fuera del estado.\n";
        fail_file = "synctest_f" + string(fail_frame) + ".txt";
        var _fh = file_text_open_write(fail_file);
        if (_fh >= 0) {
            file_text_write_string(_fh, _txt);
            file_text_close(_fh);
        }
        show_debug_message("[REBOBINA] " + _txt);
    }

    static restart = function() {
        state = game.create(12345, game.players);
        for (var i = 0; i < RB_RING; i += 1) ring_frame[i] = -1;
        frame = 0;
        tested = 0;
        fail_frame = -1;
        fail_file = "";
    }
}

function rb_synctest_hud(_t, _ox, _oy) {
    draw_set_color(c_white);
    draw_text(_ox, _oy, "SYNCTEST  frame: " + string(_t.frame) + "   rebobina " + string(_t.dist)
        + " frames en CADA frame   comprobaciones: " + string(_t.tested));
    if (_t.fail_frame >= 0) {
        draw_set_color(c_red);
        draw_text(_ox, _oy + 18, "FALLO en frame " + string(_t.fail_frame) + "  -> " + _t.fail_file + "   (R reinicia)");
    } else {
        draw_set_color(c_lime);
        draw_text(_ox, _oy + 18, "OK: rebobinar y re-simular da el mismo resultado");
    }
    draw_set_color(c_white);
}
