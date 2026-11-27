// ============================================================
// REBOBINA - Transporte por ORBITA (internet, sin IPs ni puertos)
// ============================================================
// Los paquetes de Rebobina viajan como eventos de sala de Orbita:
//   mandar   -> orb_send_room("rb", "<partida>:<paquete en base64>")
//   recibir  -> orb_on("rb", ...) los guarda hasta que la sesion los lea
// La sesion de rollback no cambia nada: solo usa send / update / poll / destroy.
//
// _partida: un numero que el host elige al empezar (igual para todos). Asi, si hay
// revancha, los paquetes que todavia vienen viajando de la partida anterior se ignoran.
//
// Antes de crear la sesion, todos deben estar en la MISMA sala de Orbita.
// Orbita reenvia cada paquete a todos los de la sala (menos a quien lo manda).
//
// Ojo: Orbita va por WebSocket (no pierde paquetes, pero si uno se atrasa, los de
// atras lo esperan). Con buen internet no se nota; con Wi-Fi o datos moviles malos
// puede haber mas tirones que con UDP directo.

#macro RB_ORB_EVENT "rb"

function RbTransportOrbita(_partida) constructor {
    prefijo = string(_partida) + ":";
    inbox = [];
    link = new RbLinkSim(0, 0, 0);   // red simulada extra (para pruebas)

    // Al llegar un paquete de otro jugador, lo guardamos si es de ESTA partida
    orb_on(RB_ORB_EVENT, function(_data, _from) {
        if (!is_string(_data)) return;
        var _n = string_length(prefijo);
        if (string_copy(_data, 1, _n) != prefijo) return;
        array_push(inbox, string_delete(_data, 1, _n));
    });

    static send = function(_buf, _size) {
        if (link.lag_ms <= 0 && link.jitter_ms <= 0 && link.loss_pct <= 0) {
            orb_send_room(RB_ORB_EVENT, prefijo + buffer_base64_encode(_buf, 0, _size));
            return;
        }
        link.push(_buf, _size);
    }
    // Manda lo que la red simulada ya "dejo salir" (pop_ready ya lo da en base64)
    static update = function() {
        var _ready = link.pop_ready();
        for (var i = 0; i < array_length(_ready); i += 1) {
            orb_send_room(RB_ORB_EVENT, prefijo + _ready[i]);
        }
    }
    static poll = function() {
        var _o = inbox;
        inbox = [];
        return _o;
    }
    static on_async = function(_map) { }   // Orbita lee la red por su cuenta
    static destroy = function() {
        orb_off(RB_ORB_EVENT);
    }
}
