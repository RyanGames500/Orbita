// ============================================================
// DEMO ROLLBACK - Teclado -> byte de input (y un bot para probar solo)
// ============================================================
// Esto NO es parte de la simulacion: aqui si se puede leer el teclado y usar random.

// Teclado: A/D o flechas = mover, W / flecha arriba / ESPACIO = saltar,
//          F / L / J = disparar, S / flecha abajo = bajar de la plataforma
function dm_read_input() {
    var _i = 0;
    if (keyboard_check(ord("A")) || keyboard_check(vk_left))  _i |= DM_IN_L;
    if (keyboard_check(ord("D")) || keyboard_check(vk_right)) _i |= DM_IN_R;
    if (keyboard_check(ord("W")) || keyboard_check(vk_up) || keyboard_check(vk_space)) _i |= DM_IN_J;
    if (keyboard_check(ord("F")) || keyboard_check(ord("L")) || keyboard_check(ord("J"))) _i |= DM_IN_S;
    if (keyboard_check(ord("S")) || keyboard_check(vk_down))  _i |= DM_IN_D;
    return _i;
}

// Bot sencillo para la prueba local: busca al rival (o enemigo) mas cercano y le dispara.
// Lee el estado que ve su sesion (eso esta bien: el bot es como un jugador apretando teclas).
function dm_bot_input(_s, _i) {
    var _p = _s.pl[_i];
    if (_p.alive == 0) return 0;
    var _tx = undefined, _ty = 0;
    if (_s.mode == DM_COOP) {
        for (var e = 0; e < DM_NENE; e += 1) {
            var _en = _s.ene[e];
            if (_en.on == 1 && (is_undefined(_tx) || abs(_en.x - _p.x) < abs(_tx - _p.x))) _tx = _en.x;
        }
        if (_s.boss.on == 1) _tx = _s.boss.x;
        _ty = DM_FLOOR * DM_SUB;
    } else {
        for (var j = 0; j < _s.np; j += 1) {
            var _o = _s.pl[j];
            if (j == _i || _o.alive == 0) continue;
            if (_s.mode == DM_TEAMS && (j mod 2) == (_i mod 2)) continue;
            if (is_undefined(_tx) || abs(_o.x - _p.x) < abs(_tx - _p.x)) { _tx = _o.x; _ty = _o.y; }
        }
    }
    var _in = 0;
    if (!is_undefined(_tx)) {
        var _d = _tx - _p.x;
        if (abs(_d) > 30000) _in |= (_d > 0) ? DM_IN_R : DM_IN_L;
        else if (abs(_d) < 12000) _in |= (_d > 0) ? DM_IN_L : DM_IN_R;
        else if (irandom(9) < 3) _in |= (_d > 0) ? DM_IN_R : DM_IN_L;
        if (abs(_ty - _p.y) < 3000 || _s.mode == DM_COOP) _in |= DM_IN_S;
        if (_ty < _p.y - 5000 && irandom(9) == 0) _in |= DM_IN_J;
        if (_ty > _p.y + 5000 && irandom(9) == 0) _in |= DM_IN_D;
    }
    if (irandom(32) == 0) _in |= DM_IN_J;
    return _in;
}
