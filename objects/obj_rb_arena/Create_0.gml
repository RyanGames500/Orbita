/// @description Modo ROLLBACK (Rebobina dentro de Orbita): menu, sala y partida
// Se entra con la tecla K desde la demo. Todo se dibuja en el Draw GUI a 1280x720.
// Textos sin tildes: la fuente por defecto no las trae.
randomize();   // solo para los bots y la semilla que elige el host (no toca la simulacion)

gui_w_antes = display_get_gui_width();
gui_h_antes = display_get_gui_height();
display_set_gui_size(1280, 720);
orb_spawn_views(false);   // aqui no queremos las instancias de los otros de la demo normal
orb_connect();
if (orb_room() != "") orb_leave_room();

estado = "menu";          // menu | sala | jugando | local | synctest
modo = DM_FFA;            // modo elegido (en la sala lo manda el host en las props)
local_n = 4;              // cuantos en la prueba local
sesion = undefined;       // RbSessionMulti de la partida online
sesiones = [];            // prueba local: una sesion por jugador
synctest = undefined;
clock = new RbClock();
cfg = global.rb_cfg;
yo = 0;                   // mi numero de jugador en la partida (0..3)
ids = [];                 // ids de Orbita de cada jugador, en orden
nombres = ["J1", "J2", "J3", "J4"];
partida = 0;              // numero de partida (lo elige el host al empezar)
mi_clave = "";
aviso = "";
aviso_t = 0;
pedir_id = -1;
pedir_que = "";
unirse_a = "";
ver_debug = false;

modos_txt = ["1 vs 1", "2 vs 2", "Todos contra todos", "Cooperativo"];
modos_sub = ["Duelo", "Equipos", "2 a 4 jugadores", "2 a 4, tipo Contra"];
modos_hint = [
    "Pelea o duelo de tanques. Es el modo con menos lag: solo dos se esperan.",
    "Equipo = jugador mod 2. Ideal para capturar la bandera en duelo.",
    "Cada uno por su cuenta. Si uno tiene mal internet, el juego espera un poquito a todos.",
    "Todos contra la maquina. Los enemigos tambien van dentro del rollback."
];

avisar = function(_t) { aviso = _t; aviso_t = 240; };

// Boton: lo dibuja y devuelve true si le hicieron clic (mismo estilo que obj_demo_salas)
boton = function(_x1, _y1, _x2, _y2, _txt, _relleno, _borde, _color_txt) {
    var _mx = device_mouse_x_to_gui(0), _my = device_mouse_y_to_gui(0);
    var _encima = point_in_rectangle(_mx, _my, _x1, _y1, _x2, _y2);
    draw_roundrect_colour_ext(_x1, _y1, _x2, _y2, 14, 14, _relleno, _relleno, false);
    draw_roundrect_colour_ext(_x1, _y1, _x2, _y2, 14, 14, _encima ? c_white : _borde, _encima ? c_white : _borde, true);
    draw_set_halign(fa_center); draw_set_valign(fa_middle);
    draw_set_colour(_color_txt);
    draw_text((_x1 + _x2) / 2, (_y1 + _y2) / 2, _txt);
    draw_set_halign(fa_left); draw_set_valign(fa_top);
    return _encima && mouse_check_button_pressed(mb_left);
};

// Cuantos jugadores pide cada modo
min_jug = function(_m) { return (_m == DM_TEAMS) ? 4 : 2; };
max_jug = function(_m) { return (_m == DM_DUEL) ? 2 : 4; };

// Todos los de la sala (yo incluido) ordenados por su puesto en la sala
jugadores_sala = function() {
    var _l = [{ id : orb_my_id(), slot : orb_slot() }];
    var _o = orb_players();
    for (var i = 0; i < array_length(_o); i += 1) array_push(_l, { id : _o[i], slot : orb_player_slot(_o[i]) });
    array_sort(_l, function(_a, _b) { return _a.slot - _b.slot; });
    return _l;
};

nombre_de = function(_id) {
    if (_id == orb_my_id()) return (orb_my_name() != "") ? orb_my_name() : "Tu";
    var _n = orb_player_name(_id);
    if (is_string(_n) && _n != "") return _n;
    return "Jugador " + string(_id);
};

ping_en_sala = function(_id) {
    if (_id == orb_my_id()) return orb_ping();
    var _st = orb_player_state(_id);
    if (is_struct(_st) && is_numeric(_st[$ "rbp"])) return _st.rbp;
    return -1;
};

modo_sala = function() {
    var _p = orb_room_props();
    if (is_struct(_p) && is_numeric(_p[$ "rbmodo"])) return clamp(_p.rbmodo, 0, 3);
    return DM_FFA;
};

terminar_partida = function() {
    if (!is_undefined(sesion)) sesion.destroy();
    sesion = undefined;
    for (var i = 0; i < array_length(sesiones); i += 1) sesiones[i].destroy();
    sesiones = [];
    synctest = undefined;
};

// ---------------- Empezar (lo manda el host a todos, el host incluido) ----------------
orb_on("rb_go", function(_d, _from) {
    if (!is_struct(_d) || !is_array(_d[$ "ids"])) return;
    var _mio = -1;
    for (var i = 0; i < array_length(_d.ids); i += 1) if (_d.ids[i] == orb_my_id()) _mio = i;
    if (_mio < 0) return;   // no estoy en esta partida
    terminar_partida();
    ids = _d.ids;
    yo = _mio;
    modo = _d.modo;
    partida = _d.partida;
    for (var j = 0; j < 4; j += 1) nombres[j] = (j < array_length(ids)) ? nombre_de(ids[j]) : ("J" + string(j + 1));
    sesion = new RbSessionMulti({
        players : array_length(ids),
        local_player : yo,
        transport : new RbTransportOrbita(partida),
        game : dm_game(modo),
        input_delay : cfg.input_delay,
        start_delay_ms : cfg.start_delay_ms
    });
    clock.reset();
    estado = "jugando";
});

// Si alguien se va de la sala a media partida
orb_on(ORB_EV_LEFT, function(_d, _from) {
    if (estado != "jugando" || is_undefined(sesion)) return;
    for (var i = 0; i < array_length(ids); i += 1) if (ids[i] == _d.player) sesion.player_left(i);
});
orb_on(ORB_EV_KICKED, function(_d, _from) {
    terminar_partida();
    estado = "menu";
    avisar("El host te saco de la sala");
});

// El host empieza (o revancha)
empezar = function() {
    var _l = jugadores_sala();
    var _m = modo_sala();
    var _n = array_length(_l);
    if (_n < min_jug(_m) || _n > max_jug(_m)) {
        avisar(modos_txt[_m] + " necesita " + ((min_jug(_m) == max_jug(_m)) ? string(min_jug(_m)) : (string(min_jug(_m)) + " a " + string(max_jug(_m)))) + " jugadores (hay " + string(_n) + ")");
        return;
    }
    var _ids = [];
    for (var i = 0; i < _n; i += 1) array_push(_ids, _l[i].id);
    orb_lock_room(true);
    orb_send_all("rb_go", { modo : _m, ids : _ids, partida : irandom_range(1, 999999) });
};

// Prueba local: varias sesiones en esta ventana, J1 con el teclado y los demas bots
iniciar_local = function() {
    terminar_partida();
    var _hub = new RbHub();
    var _n = (modo == DM_DUEL) ? 2 : local_n;
    for (var i = 0; i < _n; i += 1) {
        var _t = new RbTransportHub(_hub);
        _t.link.lag_ms = cfg.local_lag_ms;
        _t.link.jitter_ms = cfg.local_jitter_ms;
        _t.link.loss_pct = cfg.local_loss_pct;
        array_push(sesiones, new RbSessionMulti({
            players : _n, local_player : i, transport : _t, game : dm_game(modo),
            input_delay : cfg.input_delay, start_delay_ms : cfg.start_delay_ms
        }));
    }
    yo = 0;
    nombres = ["Tu", "Bot 2", "Bot 3", "Bot 4"];
    clock.reset();
    estado = "local";
};

iniciar_synctest = function() {
    terminar_partida();
    synctest = new RbSyncTest(dm_game(modo), 7);
    nombres = ["Tu", "Bot 2", "Bot 3", "Bot 4"];
    clock.reset();
    estado = "synctest";
};

crear_sala = function(_clave) {
    mi_clave = _clave;
    orb_create_room({ max : 4, password : _clave, props : { rbmodo : modo, nombre : "Rollback" } }, function(_ok, _r) {
        if (_ok) { estado = "sala"; avisar("Sala creada: comparte el codigo " + string(_r)); }
        else avisar("No se pudo crear la sala: " + string(_r));
    });
};

unirse = function(_sala, _clave) {
    unirse_a = _sala;
    orb_join_room(_sala, 0, function(_ok, _r) {
        if (_ok) { estado = "sala"; mi_clave = ""; return; }
        if (_r == "wrong_password") {
            pedir_que = "clave_unirse";
            pedir_id = get_string_async("Contrasena de la sala " + unirse_a + ":", "");
        } else if (_r == "room_locked") avisar("La partida ya empezo (sala cerrada)");
        else if (_r == "room_full") avisar("La sala esta llena");
        else avisar("No se pudo entrar: " + string(_r));
    }, _clave);
};
