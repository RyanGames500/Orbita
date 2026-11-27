// ============================================================
// DEMO ROLLBACK - Simulacion del juego (la parte "pura")
// ============================================================
// Un juego de disparos chiquito para probar Rebobina dentro de Orbita:
//   DM_DUEL  1 vs 1          DM_TEAMS 2 vs 2 (equipo = jugador mod 2)
//   DM_FFA   todos contra todos (2 a 4)
//   DM_COOP  cooperativo tipo Contra (2 a 4): enemigos, jefe, vidas
//
// REGLAS DE ORO (las mismas de cq_sim):
//  1. Todo el estado vive en UN struct. Nada en instancias.
//  2. Solo numeros ENTEROS. Posiciones en subpixeles (1 px = DM_SUB).
//  3. Nada de random(), current_time ni nada de afuera. El azar sale de state.rng.
//  4. Campo nuevo = 4 lugares: dm_state_new / dm_copy_into / dm_checksum / dm_describe.
//     El synctest atrapa al instante si olvidas copiar algo.
//
// Verificado en una copia en JavaScript (misma logica): synctest de 6000 frames
// en los 4 modos sin fallas, y en red simulada de 2 a 4 jugadores sin desyncs.

#macro DM_SUB       100
#macro DM_W         1280
#macro DM_FLOOR     580
#macro DM_PW        36
#macro DM_PH        60
#macro DM_WALK      420
#macro DM_JUMP      1250
#macro DM_GRAV      60
#macro DM_FALL_MAX  1500
#macro DM_HP        100
#macro DM_SHOOT_CD  14
#macro DM_BUL_SPD   1200
#macro DM_BUL_DMG   10
#macro DM_RESPAWN   90
#macro DM_INVULN    60
#macro DM_TIME      10800    // 3 minutos a 60 fps
#macro DM_NBUL      32
#macro DM_NENE      10

#macro DM_IN_L      1
#macro DM_IN_R      2
#macro DM_IN_J      4
#macro DM_IN_S      8
#macro DM_IN_D      16

#macro DM_DUEL      0
#macro DM_TEAMS     1
#macro DM_FFA       2
#macro DM_COOP      3

// Plataformas: x1, x2, y (pixeles). La tercera solo existe en cooperativo.
global.dm_plat = [[140, 440, 360], [840, 1140, 360], [520, 780, 430]];
global.dm_spawn = [[200, 580], [1080, 580], [290, 360], [990, 360]];

function dm_rand(_s, _n) {
    _s.rng = (_s.rng * 48271) mod 2147483647;   // Park-Miller: cabe exacto en un double
    return _s.rng mod _n;
}

function dm_player_new() {
    return { x : 0, y : 0, vx : 0, vy : 0, face : 1, hp : DM_HP, ko : 0, deaths : 0, lives : 3,
             alive : 1, respawn_t : 0, shoot_cd : 0, inv_t : 0, ground : 0, drop_t : 0, prev_in : 0 };
}

function dm_spawn_player(_s, _i) {
    var _p = _s.pl[_i];
    _p.x = global.dm_spawn[_i][0] * DM_SUB;
    _p.y = global.dm_spawn[_i][1] * DM_SUB;
    _p.vx = 0;
    _p.vy = 0;
    _p.face = ((_i mod 2) == 0) ? 1 : -1;
    _p.hp = DM_HP;
    _p.alive = 1;
    _p.respawn_t = 0;
    _p.inv_t = DM_INVULN;
    _p.drop_t = 0;
}

function dm_state_new(_seed, _np, _mode) {
    var _s = { frame : 0, rng : (_seed mod 2147483646) + 1, np : _np, mode : _mode, timer : DM_TIME,
               over : 0, winner : -1, score : 0, kills : 0, spawn_t : 120, last_hit : -1,
               pl : [], bul : [], ene : [],
               boss : { on : 0, x : 0, hp : 0, shoot_t : 0, done : 0 } };
    for (var i = 0; i < 4; i += 1) array_push(_s.pl, dm_player_new());
    for (var b = 0; b < DM_NBUL; b += 1) array_push(_s.bul, { on : 0, x : 0, y : 0, vx : 0, owner : 0 });
    for (var e = 0; e < DM_NENE; e += 1) array_push(_s.ene, { on : 0, x : 0, vx : 0, hp : 0, shoot_t : 0 });
    for (var j = 0; j < 4; j += 1) {
        dm_spawn_player(_s, j);
        _s.pl[j].inv_t = 0;
    }
    return _s;
}

// Copia TODO, campo por campo, DENTRO de _d (no crea structs nuevos)
function dm_copy_into(_d, _o) {
    _d.frame = _o.frame; _d.rng = _o.rng; _d.np = _o.np; _d.mode = _o.mode; _d.timer = _o.timer;
    _d.over = _o.over; _d.winner = _o.winner; _d.score = _o.score; _d.kills = _o.kills;
    _d.spawn_t = _o.spawn_t; _d.last_hit = _o.last_hit;
    for (var i = 0; i < 4; i += 1) {
        var _a = _d.pl[i], _b = _o.pl[i];
        _a.x = _b.x; _a.y = _b.y; _a.vx = _b.vx; _a.vy = _b.vy; _a.face = _b.face; _a.hp = _b.hp;
        _a.ko = _b.ko; _a.deaths = _b.deaths; _a.lives = _b.lives; _a.alive = _b.alive;
        _a.respawn_t = _b.respawn_t; _a.shoot_cd = _b.shoot_cd; _a.inv_t = _b.inv_t;
        _a.ground = _b.ground; _a.drop_t = _b.drop_t; _a.prev_in = _b.prev_in;
    }
    for (var k = 0; k < DM_NBUL; k += 1) {
        var _ba = _d.bul[k], _bb = _o.bul[k];
        _ba.on = _bb.on; _ba.x = _bb.x; _ba.y = _bb.y; _ba.vx = _bb.vx; _ba.owner = _bb.owner;
    }
    for (var e = 0; e < DM_NENE; e += 1) {
        var _ea = _d.ene[e], _eb = _o.ene[e];
        _ea.on = _eb.on; _ea.x = _eb.x; _ea.vx = _eb.vx; _ea.hp = _eb.hp; _ea.shoot_t = _eb.shoot_t;
    }
    _d.boss.on = _o.boss.on; _d.boss.x = _o.boss.x; _d.boss.hp = _o.boss.hp;
    _d.boss.shoot_t = _o.boss.shoot_t; _d.boss.done = _o.boss.done;
}

function dm_team(_s, _i) {
    return (_s.mode == DM_TEAMS) ? (_i mod 2) : _i;
}

function dm_fire(_s, _x, _y, _vx, _owner) {
    for (var i = 0; i < DM_NBUL; i += 1) {
        var _b = _s.bul[i];
        if (_b.on == 0) {
            _b.on = 1; _b.x = _x; _b.y = _y; _b.vx = _vx; _b.owner = _owner;
            return;
        }
    }
}

function dm_hurt_player(_s, _i, _dmg, _by) {
    var _p = _s.pl[_i];
    if (_p.alive == 0 || _p.inv_t > 0) return;
    _p.hp -= _dmg;
    _s.last_hit = _s.frame;
    if (_p.hp > 0) return;
    _p.hp = 0;
    _p.alive = 0;
    _p.deaths += 1;
    if (_by >= 0 && _by < 4 && _by != _i) _s.pl[_by].ko += 1;
    if (_s.mode == DM_COOP) {
        _p.lives -= 1;
        _p.respawn_t = (_p.lives > 0) ? DM_RESPAWN : 300;   // sin vidas: vuelve en 5 s si el equipo aguanta
    } else {
        _p.respawn_t = DM_RESPAWN;
    }
}

function dm_move_player(_s, _i, _inp) {
    var _p = _s.pl[_i];
    var _dir = 0;
    if ((_inp & DM_IN_L) != 0) _dir -= 1;
    if ((_inp & DM_IN_R) != 0) _dir += 1;
    _p.vx = _dir * DM_WALK;
    if (_dir != 0) _p.face = _dir;
    if ((_inp & DM_IN_J) != 0 && (_p.prev_in & DM_IN_J) == 0 && _p.ground == 1) {
        _p.vy = -DM_JUMP;
        _p.ground = 0;
    }
    if ((_inp & DM_IN_D) != 0 && (_p.prev_in & DM_IN_D) == 0 && _p.ground == 1 && _p.y < DM_FLOOR * DM_SUB) {
        _p.drop_t = 10;   // bajar de la plataforma
        _p.ground = 0;
    }
    _p.vy = min(_p.vy + DM_GRAV, DM_FALL_MAX);
    var _oldy = _p.y;
    _p.x = max(DM_PW * DM_SUB / 2, min((DM_W - DM_PW / 2) * DM_SUB, _p.x + _p.vx));
    _p.y += _p.vy;
    _p.ground = 0;
    if (_p.drop_t > 0) _p.drop_t -= 1;
    if (_p.vy >= 0 && _p.drop_t == 0) {
        for (var k = 0; k < array_length(global.dm_plat); k += 1) {
            if (k == 2 && _s.mode != DM_COOP) continue;
            var _pk = global.dm_plat[k];
            var _top = _pk[2] * DM_SUB;
            if (_oldy <= _top && _p.y >= _top && _p.x >= _pk[0] * DM_SUB && _p.x <= _pk[1] * DM_SUB) {
                _p.y = _top;
                _p.vy = 0;
                _p.ground = 1;
            }
        }
    }
    if (_p.y >= DM_FLOOR * DM_SUB) {
        _p.y = DM_FLOOR * DM_SUB;
        _p.vy = 0;
        _p.ground = 1;
    }
    if (_p.shoot_cd > 0) _p.shoot_cd -= 1;
    if ((_inp & DM_IN_S) != 0 && _p.shoot_cd == 0) {
        _p.shoot_cd = DM_SHOOT_CD;
        dm_fire(_s, _p.x + _p.face * 600, _p.y - 4000, _p.face * DM_BUL_SPD, _i);
    }
}

// Avanza 1 frame. _ins = un byte de input por jugador
function dm_step(_s, _ins) {
    _s.frame += 1;
    if (_s.over == 1) return;

    // ---- jugadores ----
    for (var i = 0; i < _s.np; i += 1) {
        var _p = _s.pl[i];
        if (_p.inv_t > 0) _p.inv_t -= 1;
        if (_p.alive == 0) {
            if (_p.respawn_t > 0) _p.respawn_t -= 1;
            if (_p.respawn_t == 0) {
                if (_s.mode != DM_COOP) {
                    dm_spawn_player(_s, i);
                } else {
                    var _otro = 0;
                    for (var j = 0; j < _s.np; j += 1) {
                        if (j != i && _s.pl[j].alive == 1) _otro = 1;
                    }
                    if (_p.lives > 0) dm_spawn_player(_s, i);
                    else if (_otro == 1) { _p.lives = 1; dm_spawn_player(_s, i); }
                }
            }
        } else {
            dm_move_player(_s, i, _ins[i]);
        }
        _p.prev_in = _ins[i];
    }

    // ---- balas ----
    for (var k = 0; k < DM_NBUL; k += 1) {
        var _b = _s.bul[k];
        if (_b.on == 0) continue;
        _b.x += _b.vx;
        if (_b.x < -2000 || _b.x > (DM_W + 20) * DM_SUB) { _b.on = 0; continue; }
        if (_b.owner < 4) {
            if (_s.mode != DM_COOP) {
                // bala de jugador contra jugadores rivales
                for (var q = 0; q < _s.np; q += 1) {
                    var _t = _s.pl[q];
                    if (q == _b.owner || _t.alive == 0 || dm_team(_s, q) == dm_team(_s, _b.owner)) continue;
                    if (abs(_b.x - _t.x) < DM_PW * 50 && _b.y <= _t.y && _b.y >= _t.y - DM_PH * DM_SUB) {
                        dm_hurt_player(_s, q, DM_BUL_DMG, _b.owner);
                        _b.on = 0;
                        break;
                    }
                }
            } else {
                // cooperativo: bala de jugador contra enemigos y jefe
                for (var e = 0; e < DM_NENE; e += 1) {
                    var _en = _s.ene[e];
                    if (_en.on == 0) continue;
                    if (abs(_b.x - _en.x) < 1800 && _b.y >= (DM_FLOOR - 48) * DM_SUB) {
                        _en.hp -= DM_BUL_DMG;
                        _b.on = 0;
                        _s.last_hit = _s.frame;
                        if (_en.hp <= 0) {
                            _en.on = 0;
                            _s.score += 100;
                            _s.kills += 1;
                            _s.pl[_b.owner].ko += 1;
                        }
                        break;
                    }
                }
                if (_b.on == 1 && _s.boss.on == 1 && _b.x >= _s.boss.x && _b.x <= _s.boss.x + 20000
                    && _b.y >= (DM_FLOOR - 130) * DM_SUB) {
                    _s.boss.hp -= DM_BUL_DMG;
                    _b.on = 0;
                    _s.last_hit = _s.frame;
                    if (_s.boss.hp <= 0) {
                        _s.boss.on = 0;
                        _s.boss.done = 1;
                        _s.score += 5000;
                        _s.over = 1;
                        _s.winner = 99;   // 99 = ganaron todos
                    }
                }
            }
        } else {
            // bala enemiga
            for (var q2 = 0; q2 < _s.np; q2 += 1) {
                var _t2 = _s.pl[q2];
                if (_t2.alive == 0) continue;
                if (abs(_b.x - _t2.x) < DM_PW * 50 && _b.y <= _t2.y && _b.y >= _t2.y - DM_PH * DM_SUB) {
                    dm_hurt_player(_s, q2, 15, -1);
                    _b.on = 0;
                    break;
                }
            }
        }
    }

    if (_s.mode == DM_COOP) {
        dm_step_coop(_s);
    } else {
        _s.timer -= 1;
        if (_s.timer <= 0) {
            _s.timer = 0;
            _s.over = 1;
            var _best = -1, _bk = -1;
            for (var w = 0; w < _s.np; w += 1) {
                var _sc = _s.pl[w].ko - (_s.pl[w].deaths div 2);
                if (_sc > _bk) { _bk = _sc; _best = w; }
            }
            _s.winner = (_s.mode == DM_TEAMS) ? (_best mod 2) : _best;
        }
    }
}

function dm_step_coop(_s) {
    // enemigos por la derecha hasta que sale el jefe
    if (_s.boss.on == 0 && _s.boss.done == 0) {
        _s.spawn_t -= 1;
        if (_s.spawn_t <= 0) {
            _s.spawn_t = 70 + dm_rand(_s, 60);
            for (var e = 0; e < DM_NENE; e += 1) {
                var _en = _s.ene[e];
                if (_en.on == 0) {
                    _en.on = 1;
                    _en.x = (DM_W - 20) * DM_SUB;
                    _en.vx = -(150 + dm_rand(_s, 100));
                    _en.hp = 30;
                    _en.shoot_t = 60 + dm_rand(_s, 90);
                    break;
                }
            }
        }
        if (_s.kills >= 15) {
            _s.boss.on = 1;
            _s.boss.x = 1000 * DM_SUB;
            _s.boss.hp = 600;
            _s.boss.shoot_t = 60;
        }
    }
    for (var e2 = 0; e2 < DM_NENE; e2 += 1) {
        var _n = _s.ene[e2];
        if (_n.on == 0) continue;
        _n.x += _n.vx;
        if (_n.x < -4000) { _n.on = 0; continue; }
        _n.shoot_t -= 1;
        if (_n.shoot_t <= 0) {
            _n.shoot_t = 90 + dm_rand(_s, 60);
            dm_fire(_s, _n.x - 2000, (DM_FLOOR - 30) * DM_SUB, -800, 10);
        }
        for (var i = 0; i < _s.np; i += 1) {
            var _p = _s.pl[i];
            if (_p.alive == 1 && abs(_n.x - _p.x) < 3000 && _p.y >= (DM_FLOOR - 40) * DM_SUB) dm_hurt_player(_s, i, 20, -1);
        }
    }
    if (_s.boss.on == 1) {
        _s.boss.shoot_t -= 1;
        if (_s.boss.shoot_t <= 0) {
            _s.boss.shoot_t = 45 + dm_rand(_s, 30);
            dm_fire(_s, _s.boss.x - 1000, (DM_FLOOR - 70) * DM_SUB, -900, 11);
        }
    }
    // todos sin vidas = perdieron
    var _vivos = 0;
    for (var j = 0; j < _s.np; j += 1) {
        if (_s.pl[j].alive == 1 || _s.pl[j].lives > 0) _vivos = 1;
    }
    if (_vivos == 0) {
        _s.over = 1;
        _s.winner = -2;
    }
}

function dm_mix(_h, _v) {
    return (_h * 31 + _v) mod 1000000007;
}

function dm_checksum(_s) {
    var _h = 17;
    _h = dm_mix(_h, _s.frame); _h = dm_mix(_h, _s.rng); _h = dm_mix(_h, _s.mode); _h = dm_mix(_h, _s.timer);
    _h = dm_mix(_h, _s.over); _h = dm_mix(_h, _s.winner); _h = dm_mix(_h, _s.score); _h = dm_mix(_h, _s.kills);
    _h = dm_mix(_h, _s.spawn_t); _h = dm_mix(_h, _s.last_hit);
    for (var i = 0; i < 4; i += 1) {
        var _p = _s.pl[i];
        _h = dm_mix(_h, _p.x); _h = dm_mix(_h, _p.y); _h = dm_mix(_h, _p.vx); _h = dm_mix(_h, _p.vy);
        _h = dm_mix(_h, _p.face); _h = dm_mix(_h, _p.hp); _h = dm_mix(_h, _p.ko); _h = dm_mix(_h, _p.deaths);
        _h = dm_mix(_h, _p.lives); _h = dm_mix(_h, _p.alive); _h = dm_mix(_h, _p.respawn_t); _h = dm_mix(_h, _p.shoot_cd);
        _h = dm_mix(_h, _p.inv_t); _h = dm_mix(_h, _p.ground); _h = dm_mix(_h, _p.drop_t); _h = dm_mix(_h, _p.prev_in);
    }
    for (var k = 0; k < DM_NBUL; k += 1) {
        var _b = _s.bul[k];
        _h = dm_mix(_h, _b.on); _h = dm_mix(_h, _b.x); _h = dm_mix(_h, _b.y); _h = dm_mix(_h, _b.vx); _h = dm_mix(_h, _b.owner);
    }
    for (var e = 0; e < DM_NENE; e += 1) {
        var _n = _s.ene[e];
        _h = dm_mix(_h, _n.on); _h = dm_mix(_h, _n.x); _h = dm_mix(_h, _n.vx); _h = dm_mix(_h, _n.hp); _h = dm_mix(_h, _n.shoot_t);
    }
    _h = dm_mix(_h, _s.boss.on); _h = dm_mix(_h, _s.boss.x); _h = dm_mix(_h, _s.boss.hp);
    _h = dm_mix(_h, _s.boss.shoot_t); _h = dm_mix(_h, _s.boss.done);
    if (_h < 0) _h += 1000000007;
    return _h;
}

function dm_describe(_s) {
    var _t = "frame=" + string(_s.frame) + " rng=" + string(_s.rng) + " modo=" + string(_s.mode)
        + " timer=" + string(_s.timer) + " score=" + string(_s.score) + " kills=" + string(_s.kills) + "\n";
    for (var i = 0; i < 4; i += 1) {
        var _p = _s.pl[i];
        _t += "J" + string(i + 1) + " x=" + string(_p.x) + " y=" + string(_p.y) + " vx=" + string(_p.vx)
            + " vy=" + string(_p.vy) + " hp=" + string(_p.hp) + " ko=" + string(_p.ko) + " vidas=" + string(_p.lives)
            + " vivo=" + string(_p.alive) + " resp=" + string(_p.respawn_t) + " cd=" + string(_p.shoot_cd)
            + " inv=" + string(_p.inv_t) + " suelo=" + string(_p.ground) + " drop=" + string(_p.drop_t)
            + " prev=" + string(_p.prev_in) + "\n";
    }
    _t += "jefe on=" + string(_s.boss.on) + " hp=" + string(_s.boss.hp) + "\n";
    return _t;
}

function dm_corrupt(_s) {
    _s.pl[0].hp -= 1;
}

// El "contrato" para Rebobina. _mode = DM_DUEL / DM_TEAMS / DM_FFA / DM_COOP
function dm_game(_mode) {
    var _g = {
        players   : 4,
        mode      : _mode,
        copy_into : dm_copy_into,
        step      : dm_step,
        checksum  : dm_checksum,
        describe  : dm_describe,
        corrupt   : dm_corrupt
    };
    // create(semilla, jugadores): Rebobina le pasa cuantos juegan de verdad
    _g.create = method(_g, function(_seed, _np = 4) {
        return dm_state_new(_seed, _np, mode);
    });
    return _g;
}
