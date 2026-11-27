// ============================================================
// REBOBINA - HUD de depuracion (sirve para cualquier juego)
// ============================================================
// Muestra lo que esta pasando dentro de la sesion. No toca el estado.

function rb_debug_hud(_s, _ox, _oy) {
    var _l = [];
    array_push(_l, "Estado: " + _s.estado + "   frame: " + string(_s.frame)
        + "   remoto confirmado: " + string(_s.remote_last));
    array_push(_l, "Ping (RTT): " + string(_s.rtt_ms) + " ms   delay: " + string(_s.input_delay)
        + " frames   ventaja: " + string_format(_s.adv_smooth, 1, 1));
    array_push(_l, "Rollbacks: " + string(_s.stat_rollbacks) + "   ultimo: " + string(_s.stat_last_rb)
        + "   maximo: " + string(_s.stat_max_rb) + "   frames re-simulados: " + string(_s.stat_resim));
    array_push(_l, "Esperas por prediccion: " + string(_s.stat_stall_pred)
        + "   esperas por sincronia: " + string(_s.stat_waits));
    for (var i = 0; i < array_length(_l); i += 1) {
        draw_set_color(c_white);
        draw_text(_ox, _oy + i * 18, _l[i]);
    }
    var _y = _oy + array_length(_l) * 18;
    if (_s.desync_frame >= 0) {
        draw_set_color(c_red);
        draw_text(_ox, _y, "DESYNC en frame " + string(_s.desync_frame) + "  -> " + _s.desync_file);
    } else {
        draw_set_color(c_lime);
        draw_text(_ox, _y, "Sync OK (comparado hasta frame " + string(_s.chk_ok_upto) + ")");
    }
    if (_s.msg != "") {
        draw_set_color(c_orange);
        draw_text(_ox, _y + 18, _s.msg);
    }
    draw_set_color(c_white);
}

// Indicador de conexion estilo juegos grandes:
//   siempre:       icono de senal (3 barras) + ping, arriba al centro
//   1 a 4 s:       texto pequeno "Esperando al oponente..."
//   4 s o mas:     cartel al centro con cuenta regresiva (sin tapar toda la pantalla)
//   desconectado:  cartel "El oponente se desconecto"
function rb_debug_conexion(_s, _x, _y, _w, _h) {
    if (_s.estado != "jugando" && _s.estado != "desconectado") return;
    var _cx = _x + _w / 2;

    // --- icono de senal ---
    var _q = (_s.estado == "desconectado") ? 2 : _s.calidad();
    var _col = (_q == 0) ? c_lime : ((_q == 1) ? c_yellow : c_red);
    var _barras = 3 - _q;
    for (var b = 0; b < 3; b += 1) {
        var _bx = _cx - 14 + b * 9;
        var _bh = 5 + b * 4;
        draw_set_color(b < _barras ? _col : make_color_rgb(70, 70, 80));
        draw_rectangle(_bx, _y + 22 - _bh, _bx + 6, _y + 22, false);
    }
    draw_set_halign(fa_center);
    draw_set_color(c_silver);
    draw_text(_cx, _y + 26, string(_s.rtt_ms) + " ms");

    // --- avisos ---
    var _sil = _s.silencio_ms;
    if (_s.estado == "desconectado") {
        rb_debug_cartel(_cx, _y + _h / 2, c_red, "El oponente se desconecto", "MENU o ESC para volver", "");
    } else if (_sil >= RB_WARN2_MS) {
        var _resta = max(0, (RB_TIMEOUT_MS - _sil) / 1000);
        rb_debug_cartel(_cx, _y + _h / 2, c_yellow, "Problema de conexion",
            "Esperando al oponente... " + string_format(_sil / 1000, 1, 0) + " s",
            "La partida termina en " + string_format(_resta, 1, 0) + " s");
    } else if (_sil >= RB_WARN_MS) {
        draw_set_color(c_yellow);
        draw_text(_cx, _y + 46, "Esperando al oponente...");
    }
    draw_set_halign(fa_left);
    draw_set_color(c_white);
}

function rb_debug_cartel(_cx, _cy, _col, _t1, _t2, _t3) {
    var _w = 340;
    var _h = (_t3 == "") ? 70 : 90;
    draw_set_alpha(0.85);
    draw_set_color(make_color_rgb(16, 18, 26));
    draw_roundrect(_cx - _w / 2, _cy - _h / 2, _cx + _w / 2, _cy + _h / 2, false);
    draw_set_alpha(1);
    draw_set_color(_col);
    draw_roundrect(_cx - _w / 2, _cy - _h / 2, _cx + _w / 2, _cy + _h / 2, true);
    draw_set_halign(fa_center);
    draw_text_transformed(_cx, _cy - _h / 2 + 10, _t1, 1.5, 1.5, 0);
    draw_set_color(c_white);
    draw_text(_cx, _cy - _h / 2 + 40, _t2);
    if (_t3 != "") {
        draw_set_color(c_silver);
        draw_text(_cx, _cy - _h / 2 + 60, _t3);
    }
}
