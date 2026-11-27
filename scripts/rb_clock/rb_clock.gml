// ============================================================
// REBOBINA - Reloj de tiempo fijo
// ============================================================
// Problema: si un Step = un frame, una PC que dibuja a 45 fps simula
// el juego mas lento. Solucion: contar tiempo REAL y correr la
// simulacion cuantas veces haga falta para ir a 60 por segundo.
//
// Uso (en el Step):
//   var _n = clock.ticks();
//   repeat (_n) session.update(input);
//
// A 60 fps: casi siempre 1. A 30 fps: 2. Si la ventana se congelo: hasta RB_MAX_TICKS.

function RbClock() constructor {
    acc = 0;

    static ticks = function() {
        var _dt = delta_time / 1000000;      // segundos desde el Step anterior
        if (_dt > 0.25) _dt = 0.25;          // si se congelo mucho, no intentes recuperar todo
        acc += _dt;
        var _n = 0;
        // el -0.002 tolera la pequena variacion de tiempo entre Steps,
        // para que a 60 fps salga 1,1,1,1 y no 1,0,2,1
        while (acc >= RB_FRAME_SEC - 0.002 && _n < RB_MAX_TICKS) {
            acc -= RB_FRAME_SEC;
            _n += 1;
        }
        return _n;
    }

    static reset = function() {
        acc = 0;
    }
}
