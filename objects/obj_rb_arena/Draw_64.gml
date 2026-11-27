/// @description Dibujar menu, sala y partida (1280x720)
var _fondo = make_colour_rgb(15, 21, 48), _borde = make_colour_rgb(44, 54, 87), _acento = make_colour_rgb(94, 230, 208);
var _gris = DM_COL_GRIS, _oro = DM_COL_ORO, _btn = make_colour_rgb(23, 32, 64), _sel = make_colour_rgb(28, 42, 85);
draw_set_halign(fa_left); draw_set_valign(fa_top);

// ===================== MENU =====================
if (estado == "menu") {
    draw_set_colour(DM_COL_BG); draw_rectangle(0, 0, 1280, 720, false);
    draw_set_colour(c_white);
    draw_text_transformed(44, 34, "MODO ROLLBACK", 2, 2, 0);
    draw_set_colour(_gris);
    draw_text(44, 82, "Rebobina dentro de Orbita: hasta 4 jugadores, sin IPs ni puertos. Elige el modo y crea una sala.");
    draw_text(44, 130, "MODO");
    for (var m = 0; m < 4; m += 1) {
        var _x1 = 44 + m * 250;
        var _on = (modo == m);
        if (boton(_x1, 152, _x1 + 236, 212, modos_txt[m], _on ? _sel : _fondo, _on ? make_colour_rgb(143, 179, 255) : _borde, _on ? c_white : make_colour_rgb(180, 190, 214))) modo = m;
        draw_set_colour(_gris); draw_text(_x1 + 4, 218, modos_sub[m]);
    }
    if (boton(44, 280, 430, 350, "+ CREAR SALA", _acento, _acento, c_black)) {
        pedir_que = "clave_crear";
        pedir_id = get_string_async("Contrasena de la sala (vacio = sin contrasena):", "");
    }
    if (boton(450, 280, 836, 350, "Unirse con codigo", _btn, _borde, c_white)) {
        pedir_que = "codigo";
        pedir_id = get_string_async("Codigo de la sala:", "");
    }
    draw_set_colour(_gris);
    draw_text(44, 390, "SIN INTERNET (para probar tu juego)");
    var _txt_local = (modo == DM_DUEL) ? "Prueba local: tu + 1 bot" : ("Prueba local: tu + " + string(local_n - 1) + " bots");
    if (boton(44, 414, 430, 474, _txt_local, _btn, _borde, c_white)) iniciar_local();
    if (modo != DM_DUEL && boton(450, 414, 600, 474, "Jugadores: " + string(local_n), _btn, _borde, c_white)) {
        local_n = (local_n >= 4) ? 2 : local_n + 1;
    }
    if (boton(620, 414, 836, 474, "Synctest", _btn, _borde, c_white)) iniciar_synctest();
    draw_set_colour(_gris);
    draw_text(44, 484, "La prueba local simula 50 ms de lag. El synctest rebobina 7 frames en cada frame: si dice OK, tu juego aguanta el rollback.");
    draw_text(44, 660, "Controles: A/D o flechas mover   W/ESPACIO saltar   F/J/L disparar   S bajar   ESC volver a la demo de Orbita");
    draw_set_colour(orb_is_connected() ? DM_COL_VERDE : DM_COL_ROJO);
    draw_text(44, 684, orb_is_connected() ? ("Conectado a Orbita (" + string(orb_ping()) + " ms)") : ("Orbita: " + orb_status()));
}

// ===================== SALA =====================
else if (estado == "sala") {
    draw_set_colour(DM_COL_BG); draw_rectangle(0, 0, 1280, 720, false);
    var _l = jugadores_sala();
    var _m = modo_sala();
    var _host = orb_is_host();
    draw_set_colour(c_white);
    draw_text_transformed(44, 28, "SALA " + orb_room(), 2, 2, 0);
    draw_set_colour(_gris);
    draw_text(44, 74, modos_txt[_m] + "   |   " + string(array_length(_l)) + "/" + string(max_jug(_m)) + " jugadores   |   Rollback");
    // codigo y contrasena
    draw_roundrect_colour_ext(900, 24, 1070, 84, 12, 12, _fondo, _fondo, false);
    draw_set_colour(_gris); draw_text(914, 32, "CODIGO");
    draw_set_colour(c_white); draw_text_transformed(914, 50, orb_room(), 1.5, 1.5, 0);
    if (mi_clave != "") {
        draw_roundrect_colour_ext(1084, 24, 1236, 84, 12, 12, _fondo, _fondo, false);
        draw_set_colour(_gris); draw_text(1098, 32, "CONTRASENA");
        draw_set_colour(_oro); draw_text_transformed(1098, 50, mi_clave, 1.5, 1.5, 0);
    }
    // modos (solo el host los cambia)
    draw_set_colour(_gris); draw_text(44, 104, _host ? "MODO (lo eliges tu, eres el host)" : "MODO (lo elige el host)");
    for (var m2 = 0; m2 < 4; m2 += 1) {
        var _bx = 44 + m2 * 250;
        var _on2 = (_m == m2);
        if (boton(_bx, 126, _bx + 236, 176, modos_txt[m2], _on2 ? _sel : _fondo, _on2 ? make_colour_rgb(143, 179, 255) : _borde, _on2 ? c_white : make_colour_rgb(180, 190, 214)) && _host) {
            orb_set_room_props({ rbmodo : m2 });
        }
    }
    // grupos de puestos segun el modo
    var _grupos;
    if (_m == DM_DUEL) _grupos = [{ n : "Jugador 1", c : global.dm_tint[0], s : [0] }, { n : "Jugador 2", c : global.dm_tint[1], s : [1] }];
    else if (_m == DM_TEAMS) _grupos = [{ n : "Equipo rojo", c : global.dm_tint[0], s : [0, 2] }, { n : "Equipo azul", c : global.dm_tint[1], s : [1, 3] }];
    else if (_m == DM_FFA) _grupos = [{ n : "Jugador 1", c : global.dm_tint[0], s : [0] }, { n : "Jugador 2", c : global.dm_tint[1], s : [1] },
                                      { n : "Jugador 3", c : global.dm_tint[2], s : [2] }, { n : "Jugador 4", c : global.dm_tint[3], s : [3] }];
    else _grupos = [{ n : "Equipo", c : DM_COL_VERDE, s : [0, 1, 2, 3] }];
    var _ng = array_length(_grupos);
    var _gw = (1192 - (_ng - 1) * 18) / _ng;
    for (var g = 0; g < _ng; g += 1) {
        var _gx = 44 + g * (_gw + 18), _gy = 200;
        var _gr = _grupos[g];
        var _gh = 46 + array_length(_gr.s) * 62;
        draw_roundrect_colour_ext(_gx, _gy, _gx + _gw, _gy + _gh, 16, 16, _fondo, _fondo, false);
        draw_set_colour(_gr.c);
        draw_rectangle(_gx + 8, _gy, _gx + _gw - 8, _gy + 3, false);
        draw_text(_gx + 14, _gy + 14, string_upper(_gr.n));
        for (var k = 0; k < array_length(_gr.s); k += 1) {
            var _idx = _gr.s[k];
            var _sy = _gy + 42 + k * 62;
            if (_idx < array_length(_l) && _idx < max_jug(_m)) {
                var _pid = _l[_idx].id;
                draw_roundrect_colour_ext(_gx + 10, _sy, _gx + _gw - 10, _sy + 52, 10, 10, make_colour_rgb(20, 27, 56), make_colour_rgb(20, 27, 56), false);
                draw_roundrect_colour_ext(_gx + 20, _sy + 9, _gx + 54, _sy + 43, 8, 8, global.dm_tint[_idx], global.dm_tint[_idx], false);
                draw_set_halign(fa_center); draw_set_colour(DM_COL_BG);
                draw_text(_gx + 37, _sy + 18, "J" + string(_idx + 1));
                draw_set_halign(fa_left); draw_set_colour(c_white);
                draw_text(_gx + 64, _sy + 10, string_copy(nombre_de(_pid), 1, 16) + ((_pid == orb_my_id()) ? " (tu)" : ""));
                if (_pid == orb_host_id()) { draw_set_colour(_oro); draw_text(_gx + 64, _sy + 28, "HOST"); }
                var _ms = ping_en_sala(_pid);
                if (_ms >= 0) {
                    dm_draw_bars(_gx + _gw - 100, _sy + 34, _ms, 1);
                    draw_set_colour(make_colour_rgb(180, 190, 214));
                    draw_set_halign(fa_right);
                    draw_text(_gx + _gw - 20, _sy + 18, string(_ms) + " ms");
                    draw_set_halign(fa_left);
                }
            } else {
                draw_set_colour(_borde);
                draw_roundrect_ext(_gx + 10, _sy, _gx + _gw - 10, _sy + 52, 10, 10, true);
                draw_set_colour(make_colour_rgb(107, 120, 150));
                draw_text(_gx + 24, _sy + 18, "Esperando jugador...");
            }
        }
    }
    // abajo
    draw_set_colour(_gris);
    draw_text(44, 606, modos_hint[_m]);
    draw_text(44, 626, "El ping de cada uno es contra el servidor. Con mas de ~150 ms se avisa en amarillo.");
    if (boton(820, 600, 950, 660, "Salir", DM_COL_BG, _borde, c_white)) { orb_leave_room(); estado = "menu"; }
    if (_host) {
        if (boton(966, 600, 1236, 660, "EMPEZAR", _acento, _acento, c_black)) empezar();
    } else {
        draw_set_colour(_gris);
        draw_set_halign(fa_right);
        draw_text(1236, 622, "Esperando a que el host empiece...");
        draw_set_halign(fa_left);
    }
}

// ===================== PARTIDA (online, local o synctest) =====================
else {
    var _ses = undefined;
    var _st = undefined;
    if (estado == "jugando") _ses = sesion;
    else if (estado == "local" && array_length(sesiones) > 0) _ses = sesiones[0];
    if (!is_undefined(_ses) && _ses.estado == "jugando") _st = _ses.state;
    if (estado == "synctest" && !is_undefined(synctest)) _st = synctest.state;

    if (is_undefined(_st)) {
        draw_set_colour(DM_COL_BG); draw_rectangle(0, 0, 1280, 720, false);
        var _t1 = "Conectando con los demas...";
        var _t2 = "Midiendo el ping con cada jugador";
        if (!is_undefined(_ses)) {
            if (_ses.estado == "cuenta") { _t1 = "Empieza en un momento..."; _t2 = "Todos listos"; }
            if (_ses.estado == "desconectado") { _t1 = "No se pudo empezar"; _t2 = _ses.msg; }
        }
        dm_draw_cartel(640, 340, c_white, _t1, _t2 + "   (ESC para salir)");
    } else {
        dm_draw_world(_st, yo);
        var _hud_ses = (estado == "jugando") ? _ses : undefined;
        if (_st.mode == DM_COOP) dm_draw_hud_coop(_st, _hud_ses, nombres, yo);
        else dm_draw_hud_versus(_st, _hud_ses, nombres, yo);

        if (!is_undefined(_ses)) {
            // avisos de conexion
            if (_ses.estado == "desconectado") {
                dm_draw_cartel(640, 300, DM_COL_ROJO, "Partida terminada", _ses.msg + "   ESC: salir");
            } else if (_ses.silencio_ms >= RB_WARN2_MS) {
                var _resta = max(0, (RB_TIMEOUT_MS - _ses.silencio_ms) / 1000);
                dm_draw_cartel(640, 300, _oro, "Problema de conexion con " + nombres[max(0, _ses.quien_falta)],
                    "La partida termina en " + string_format(_resta, 1, 0) + " s si no vuelve");
            } else if (_ses.silencio_ms >= RB_WARN_MS) {
                draw_set_halign(fa_center); draw_set_colour(_oro);
                draw_text(640, 120, "Esperando a " + nombres[max(0, _ses.quien_falta)] + "...");
                draw_set_halign(fa_left);
            }
            draw_set_colour(_gris);
            var _sync = (_ses.desync_frame >= 0) ? ("DESYNC en frame " + string(_ses.desync_frame) + " con J" + string(_ses.desync_player + 1) + " -> " + _ses.desync_file) : "Sync OK";
            draw_set_colour((_ses.desync_frame >= 0) ? DM_COL_ROJO : _gris);
            draw_text(20, 694, "rollback max " + string(_ses.stat_max_rb) + " frames   |   " + _sync + "   |   delay " + string(_ses.input_delay)
                + ((estado == "local") ? "   |   PRUEBA LOCAL (R reinicia)" : "") + "   |   H: datos");
            if (ver_debug) rb_debug_hud(_ses, 20, 470);
        }
        if (estado == "synctest") rb_synctest_hud(synctest, 20, 676);
        if (_st.over == 1) {
            var _sub = "R: otra vez   ESC: menu";
            if (estado == "jugando") _sub = orb_is_host() ? "ENTER: revancha   ESC: salir" : "Esperando revancha del host...   ESC: salir";
            dm_draw_final(_st, nombres, _sub);
        }
    }
}

// aviso corto abajo al centro
if (aviso_t > 0) {
    draw_set_halign(fa_center); draw_set_colour(_oro);
    draw_text(640, 560, aviso);
    draw_set_halign(fa_left);
}
draw_set_colour(c_white);
