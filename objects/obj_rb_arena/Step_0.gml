/// @description Teclas, ping en la sala y ticks de la simulacion
if (aviso_t > 0) aviso_t -= 1;
if (keyboard_check_pressed(ord("H"))) ver_debug = !ver_debug;

// En la sala, cada uno publica su ping al servidor para que los demas lo vean
if (estado == "sala") {
    global.orb_state = { rbp : orb_ping() };
    // si por algo salimos de la sala (nos sacaron, se cayo...), volver al menu
    if (orb_is_connected() && orb_room() == "") estado = "menu";
}

// ---------------- MENU ----------------
if (estado == "menu") {
    if (keyboard_check_pressed(vk_escape)) room_goto(rm_demo);   // volver a la demo normal de Orbita
    exit;
}

// ---------------- SALA ----------------
if (estado == "sala") {
    if (keyboard_check_pressed(vk_escape)) {
        orb_leave_room();
        estado = "menu";
    }
    exit;
}

// ---------------- EN PARTIDA ----------------
if (keyboard_check_pressed(vk_escape)) {
    // Online: salir de la sala avisa a los demas al instante (su partida termina con "J? se salio")
    if (estado == "jugando") orb_leave_room();
    terminar_partida();
    estado = "menu";
    exit;
}

// Revancha (el host, cuando ya termino)
if (estado == "jugando" && keyboard_check_pressed(vk_enter) && orb_is_host()
    && !is_undefined(sesion) && sesion.estado == "jugando" && sesion.state.over == 1) {
    empezar();
    exit;
}
if ((estado == "local" || estado == "synctest") && keyboard_check_pressed(ord("R"))) {
    if (estado == "local") iniciar_local(); else iniciar_synctest();
    exit;
}
// F9: desync a proposito en mi maquina (para ver que el detector funciona)
if (estado == "jugando" && !is_undefined(sesion) && keyboard_check_pressed(vk_f9)) sesion.inject_bug();

// El teclado se lee UNA vez por Step; cada tick de 60 fps usa ese valor
var _in = dm_read_input();
var _ticks = clock.ticks();
repeat (_ticks) {
    if (estado == "jugando" && !is_undefined(sesion)) {
        sesion.update(_in);
    } else if (estado == "local") {
        for (var i = 0; i < array_length(sesiones); i += 1) {
            var _s = sesiones[i];
            var _v = 0;
            if (i == 0) _v = _in;
            else if (_s.estado == "jugando") _v = dm_bot_input(_s.state, i);
            _s.update(_v);
        }
    } else if (estado == "synctest") {
        var _st = synctest.state;
        var _ins = [_in, dm_bot_input(_st, 1), dm_bot_input(_st, 2), dm_bot_input(_st, 3)];
        synctest.update(_ins);
    }
}
