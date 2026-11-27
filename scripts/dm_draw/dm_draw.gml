// ============================================================
// DEMO ROLLBACK - Dibujo (solo LEE el estado, nunca lo cambia)
// ============================================================
// Se dibuja en el Draw GUI a 1280x720. Textos sin tildes: la fuente por defecto no las trae.

global.dm_tint = [make_colour_rgb(255, 138, 122), make_colour_rgb(127, 176, 255),
                  make_colour_rgb(242, 200, 121), make_colour_rgb(94, 230, 160)];
#macro DM_COL_BG     make_colour_rgb(10, 14, 28)
#macro DM_COL_CARD   make_colour_rgb(15, 21, 48)
#macro DM_COL_LINE   make_colour_rgb(30, 38, 64)
#macro DM_COL_PLAT   make_colour_rgb(42, 52, 96)
#macro DM_COL_GRIS   make_colour_rgb(147, 160, 189)
#macro DM_COL_ORO    make_colour_rgb(242, 200, 121)
#macro DM_COL_VERDE  make_colour_rgb(94, 230, 160)
#macro DM_COL_ROJO   make_colour_rgb(255, 122, 107)

function dm_ping_col(_ms) {
    if (_ms < 100) return DM_COL_VERDE;
    if (_ms < 160) return DM_COL_ORO;
    return make_colour_rgb(255, 178, 122);
}

// Barritas de senal (3) con color segun el ping
function dm_draw_bars(_x, _y, _ms, _escala) {
    var _c = dm_ping_col(_ms);
    var _lvl = (_ms < 100) ? 3 : ((_ms < 160) ? 2 : 1);
    for (var b = 0; b < 3; b += 1) {
        var _h = (6 + b * 5) * _escala;
        var _bx = _x + b * 7 * _escala;
        draw_set_colour(b < _lvl ? _c : make_colour_rgb(44, 54, 87));
        draw_rectangle(_bx, _y - _h, _bx + 4 * _escala, _y, false);
    }
}

// ---- El mundo: piso, plataformas, jugadores, balas, enemigos y jefe ----
function dm_draw_world(_s, _yo) {
    draw_set_colour(DM_COL_BG);
    draw_rectangle(0, 0, DM_W, 720, false);
    draw_set_colour(make_colour_rgb(28, 39, 66));
    draw_rectangle(0, DM_FLOOR, DM_W, 720, false);
    for (var k = 0; k < array_length(global.dm_plat); k += 1) {
        if (k == 2 && _s.mode != DM_COOP) continue;
        var _pk = global.dm_plat[k];
        draw_set_colour(DM_COL_PLAT);
        draw_roundrect_ext(_pk[0], _pk[2], _pk[1], _pk[2] + 14, 8, 8, false);
    }
    // enemigos y jefe (cooperativo)
    for (var e = 0; e < DM_NENE; e += 1) {
        var _en = _s.ene[e];
        if (_en.on == 0) continue;
        var _ex = _en.x / DM_SUB;
        draw_set_colour(make_colour_rgb(138, 74, 90));
        draw_roundrect_ext(_ex - 17, DM_FLOOR - 48, _ex + 17, DM_FLOOR, 8, 8, false);
        draw_set_colour(make_colour_rgb(200, 105, 124));
        draw_roundrect_ext(_ex - 17, DM_FLOOR - 48, _ex + 17, DM_FLOOR, 8, 8, true);
    }
    if (_s.boss.on == 1) {
        var _bx = _s.boss.x / DM_SUB;
        draw_set_colour(make_colour_rgb(90, 46, 58));
        draw_roundrect_ext(_bx, DM_FLOOR - 130, _bx + 200, DM_FLOOR, 16, 16, false);
        draw_set_colour(DM_COL_ROJO);
        draw_roundrect_ext(_bx, DM_FLOOR - 130, _bx + 200, DM_FLOOR, 16, 16, true);
        draw_rectangle(_bx - 50, DM_FLOOR - 95, _bx + 20, DM_FLOOR - 79, false);   // canon
    }
    // jugadores
    for (var i = 0; i < _s.np; i += 1) {
        var _p = _s.pl[i];
        if (_p.alive == 0) continue;
        var _px = _p.x / DM_SUB, _py = _p.y / DM_SUB;
        var _c = global.dm_tint[i];
        draw_set_alpha((_p.inv_t > 0 && (_p.inv_t div 4) mod 2 == 0) ? 0.4 : 1);   // parpadea al reaparecer
        draw_set_colour(_c);
        draw_roundrect_ext(_px - DM_PW / 2, _py - DM_PH, _px + DM_PW / 2, _py, 8, 8, false);
        draw_set_colour(DM_COL_BG);   // "ojo" para saber hacia donde mira
        draw_rectangle(_px + _p.face * 8 - 3, _py - DM_PH + 14, _px + _p.face * 8 + 3, _py - DM_PH + 20, false);
        draw_set_alpha(1);
        draw_set_halign(fa_center);
        draw_set_colour(_c);
        draw_text(_px, _py - DM_PH - 20, (i == _yo) ? "TU" : ("J" + string(i + 1)));
        draw_set_halign(fa_left);
    }
    // balas
    for (var b = 0; b < DM_NBUL; b += 1) {
        var _bl = _s.bul[b];
        if (_bl.on == 0) continue;
        draw_set_colour((_bl.owner < 4) ? make_colour_rgb(255, 231, 168) : DM_COL_ROJO);
        draw_roundrect_ext(_bl.x / DM_SUB - 7, _bl.y / DM_SUB - 3, _bl.x / DM_SUB + 7, _bl.y / DM_SUB + 3, 4, 4, false);
    }
    draw_set_colour(c_white);
}

// ---- HUD de versus (1v1, 2v2, todos contra todos) ----
// _ses: la sesion (para el ping) o undefined en prueba local. _nombres: array de nombres
function dm_draw_hud_versus(_s, _ses, _nombres, _yo) {
    var _n = _s.np;
    var _cw = 250, _gap = 12;
    var _total = _n * _cw + (_n - 1) * _gap + 140;
    var _x0 = (DM_W - _total) / 2;
    var _cx = 0;
    for (var i = 0; i < _n; i += 1) {
        if (i == _n div 2) _cx += 140 + _gap;   // hueco del centro para el reloj
        var _x = _x0 + _cx, _y = 14;
        var _p = _s.pl[i];
        var _c = global.dm_tint[i];
        draw_set_colour(DM_COL_CARD);
        draw_roundrect_ext(_x, _y, _x + _cw, _y + 72, 10, 10, false);
        draw_set_colour(_c);
        draw_rectangle(_x, _y + 4, _x + 3, _y + 68, false);
        draw_text(_x + 12, _y + 8, "J" + string(i + 1));
        draw_set_colour(c_white);
        draw_text(_x + 42, _y + 8, string_copy(_nombres[i], 1, 14) + ((i == _yo) ? " (tu)" : ""));
        if (!is_undefined(_ses) && i != _yo) {
            var _ms = _ses.ping_de(i);
            draw_set_colour(dm_ping_col(_ms));
            draw_set_halign(fa_right);
            draw_text(_x + _cw - 10, _y + 8, string(_ms) + " ms");
            draw_set_halign(fa_left);
        }
        draw_set_colour(DM_COL_LINE);
        draw_roundrect_ext(_x + 12, _y + 32, _x + _cw - 12, _y + 40, 4, 4, false);
        draw_set_colour(_c);
        var _hw = (_cw - 24) * _p.hp / DM_HP;
        if (_hw > 1) draw_roundrect_ext(_x + 12, _y + 32, _x + 12 + _hw, _y + 40, 4, 4, false);
        draw_set_colour(DM_COL_GRIS);
        draw_text(_x + 12, _y + 48, "KOs: " + string(_p.ko) + ((_s.mode == DM_TEAMS) ? ((i mod 2 == 0) ? "   equipo rojo" : "   equipo azul") : ""));
        _cx += _cw + _gap;
    }
    // centro: senal, ping y reloj
    var _mx = DM_W / 2;
    if (!is_undefined(_ses)) {
        dm_draw_bars(_mx - 10, 34, _ses.rtt_ms, 1);
        draw_set_halign(fa_center);
        draw_set_colour(DM_COL_GRIS);
        draw_text(_mx, 38, string(_ses.rtt_ms) + " ms");
    }
    draw_set_halign(fa_center);
    draw_set_colour(c_white);
    var _seg = _s.timer div 60;
    draw_text_transformed(_mx, 56, string(_seg div 60) + ":" + string_replace_all(string_format(_seg mod 60, 2, 0), " ", "0"), 1.6, 1.6, 0);
    draw_set_halign(fa_left);
}

// ---- HUD de cooperativo ----
function dm_draw_hud_coop(_s, _ses, _nombres, _yo) {
    for (var i = 0; i < _s.np; i += 1) {
        var _p = _s.pl[i];
        var _y = 14 + i * 30;
        draw_set_colour(DM_COL_CARD);
        draw_roundrect_ext(20, _y, 290, _y + 26, 8, 8, false);
        draw_set_colour(global.dm_tint[i]);
        draw_rectangle(30, _y + 8, 40, _y + 18, false);
        draw_text(48, _y + 5, "J" + string(i + 1));
        draw_set_colour(c_white);
        draw_text(80, _y + 5, string_copy(_nombres[i], 1, 10) + ((i == _yo) ? " (tu)" : ""));
        draw_text(190, _y + 5, (_p.lives > 0 || _p.alive == 1) ? ("Vidas " + string(_p.lives)) : "Sin vidas");
        if (!is_undefined(_ses) && i != _yo) {
            var _ms = _ses.ping_de(i);
            draw_set_colour(dm_ping_col(_ms));
            draw_set_halign(fa_right);
            draw_text(282, _y + 5, string(_ms));
            draw_set_halign(fa_left);
        }
    }
    if (_s.boss.on == 1) {
        draw_set_halign(fa_center);
        draw_set_colour(make_colour_rgb(255, 156, 138));
        draw_text(DM_W / 2, 16, "TANQUE JEFE");
        draw_set_halign(fa_left);
        draw_set_colour(make_colour_rgb(42, 26, 34));
        draw_roundrect_ext(420, 40, 980, 52, 6, 6, false);
        draw_set_colour(DM_COL_ROJO);
        var _bw = 560 * _s.boss.hp / 600;
        if (_bw > 1) draw_roundrect_ext(420, 40, 420 + _bw, 52, 6, 6, false);
    } else if (_s.boss.done == 0) {
        draw_set_halign(fa_center);
        draw_set_colour(DM_COL_GRIS);
        draw_text(DM_W / 2, 16, "Enemigos: " + string(_s.kills) + " / 15 para que salga el jefe");
        draw_set_halign(fa_left);
    }
    draw_set_halign(fa_right);
    draw_set_colour(DM_COL_GRIS);
    draw_text(DM_W - 24, 16, "PUNTOS DEL EQUIPO");
    draw_set_colour(c_white);
    draw_text_transformed(DM_W - 24, 34, string(_s.score), 1.6, 1.6, 0);
    draw_set_halign(fa_left);
    // aviso de quien se quedo sin vidas
    for (var j = 0; j < _s.np; j += 1) {
        var _q = _s.pl[j];
        if (_q.alive == 0 && _q.lives <= 0 && _s.over == 0) {
            dm_draw_cartel(DM_W / 2, 170, DM_COL_ORO, _nombres[j] + " se quedo sin vidas",
                "Vuelve en " + string(ceil(_q.respawn_t / 60)) + " s si el equipo aguanta");
            break;
        }
    }
}

function dm_draw_cartel(_cx, _cy, _col, _t1, _t2) {
    var _w = 420, _h = 64;
    draw_set_alpha(0.88);
    draw_set_colour(make_colour_rgb(16, 18, 26));
    draw_roundrect_ext(_cx - _w / 2, _cy - _h / 2, _cx + _w / 2, _cy + _h / 2, 12, 12, false);
    draw_set_alpha(1);
    draw_set_colour(make_colour_rgb(44, 54, 87));
    draw_roundrect_ext(_cx - _w / 2, _cy - _h / 2, _cx + _w / 2, _cy + _h / 2, 12, 12, true);
    draw_set_halign(fa_center);
    draw_set_colour(_col);
    draw_text(_cx, _cy - 20, _t1);
    draw_set_colour(make_colour_rgb(180, 190, 214));
    draw_text(_cx, _cy + 2, _t2);
    draw_set_halign(fa_left);
    draw_set_colour(c_white);
}

// ---- Fin de la partida ----
// _sub: lo que se puede hacer (ej. "ENTER: revancha   ESC: salir")
function dm_draw_final(_s, _nombres, _sub) {
    var _t = "";
    if (_s.mode == DM_COOP) _t = (_s.winner == 99) ? "VICTORIA: el jefe cayo!" : "DERROTA: se acabaron las vidas";
    else if (_s.mode == DM_TEAMS) _t = "GANO EL EQUIPO " + ((_s.winner == 0) ? "ROJO" : "AZUL");
    else _t = "GANO " + _nombres[max(0, _s.winner)];
    dm_draw_cartel(DM_W / 2, 300, DM_COL_ORO, _t, _sub);
}
