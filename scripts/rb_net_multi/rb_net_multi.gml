// ============================================================
// REBOBINA - Transporte local para 2 a 4 jugadores (en una sola ventana)
// ============================================================
// Para probar RbSessionMulti sin red: varias sesiones en el mismo juego,
// conectadas por un "centro" (hub). Cada paquete que alguien manda le llega
// a todos los demas, pasando por la red simulada (lag, jitter, perdida) de quien lo manda.
//
// Uso:
//   var _hub = new RbHub();
//   var _t0 = new RbTransportHub(_hub);   // jugador 0
//   var _t1 = new RbTransportHub(_hub);   // jugador 1 ... hasta 4
//   (y a cada sesion le das su transporte)

function RbHub() constructor {
    members = [];   // los RbTransportHub conectados
}

function RbTransportHub(_hub) constructor {
    hub = _hub;
    array_push(hub.members, self);
    link = new RbLinkSim(0, 0, 0);   // red simulada en MI salida
    inbox = [];

    static send = function(_buf, _size) {
        link.push(_buf, _size);
    }
    // Lo que mi red simulada ya "dejo salir" se reparte a todos los demas
    static update = function() {
        var _ready = link.pop_ready();
        if (array_length(_ready) == 0) return;
        for (var m = 0; m < array_length(hub.members); m += 1) {
            var _t = hub.members[m];
            if (_t == self) continue;
            for (var i = 0; i < array_length(_ready); i += 1) array_push(_t.inbox, _ready[i]);
        }
    }
    static poll = function() {
        var _o = inbox;
        inbox = [];
        return _o;
    }
    static on_async = function(_map) { }
    static destroy = function() { }
}
