// ============================================================
// REBOBINA - Transporte (como viajan los paquetes)
// ============================================================
// La sesion de rollback NO sabe si hay red real o no. Solo usa:
//   transport.send(buffer, tamano)  -> mandar un paquete
//   transport.update()              -> entregar lo que ya "llego"
//   transport.poll()                -> array de paquetes recibidos (base64)
//   transport.on_async(async_load)  -> (solo UDP) llamar desde Async Networking
//   transport.destroy()
// Asi mas adelante puedes escribir RbTransportRelay (tu servidor Node)
// o RbTransportSteam sin tocar la sesion.
//
// NOTA: aqui SI usamos irandom/current_time. Esta bien: el transporte
// no es parte de la simulacion, no se guarda ni se re-simula.

// ---------- Simulador de red mala ----------
// Retrasa, desordena (jitter) y pierde paquetes a proposito.
function RbLinkSim(_lag, _jitter, _loss) constructor {
    lag_ms = _lag;
    jitter_ms = _jitter;
    loss_pct = _loss;
    queue = [];   // { t : momento de entrega, data : base64 }

    static push = function(_buf, _size) {
        if (loss_pct > 0 && irandom(99) < loss_pct) return;   // paquete perdido
        var _delay = lag_ms;
        if (jitter_ms > 0) _delay += irandom(jitter_ms);
        array_push(queue, { t : current_time + _delay, data : buffer_base64_encode(_buf, 0, _size) });
    }

    // Saca y devuelve los paquetes cuyo tiempo ya se cumplio
    static pop_ready = function() {
        var _out = [];
        var _keep = [];
        var _now = current_time;
        for (var i = 0; i < array_length(queue); i += 1) {
            var _q = queue[i];
            if (_q.t <= _now) array_push(_out, _q.data);
            else array_push(_keep, _q);
        }
        queue = _keep;
        return _out;
    }
}

// ---------- Tubo local: dos sesiones en el mismo juego ----------
function RbTransportPipe() constructor {
    other_side = undefined;          // el otro RbTransportPipe
    link = new RbLinkSim(0, 0, 0);   // red simulada en MI salida
    inbox = [];

    static send = function(_buf, _size) {
        link.push(_buf, _size);
    }
    // El RECEPTOR recoge de la cola del otro lo que ya "llego"
    static update = function() {
        var _ready = other_side.link.pop_ready();
        for (var i = 0; i < array_length(_ready); i += 1) {
            array_push(inbox, _ready[i]);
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

// ---------- UDP directo ----------
// Host: _remote_ip = "" (aprende la direccion del primer paquete que llegue).
// Cliente: _remote_ip = IP del host.
function RbTransportUdp(_local_port, _remote_ip, _remote_port) constructor {
    sock = network_create_socket_ext(network_socket_udp, _local_port);
    ok = (sock >= 0);
    local_port = _local_port;
    remote_ip = _remote_ip;
    remote_port = _remote_port;
    learn_remote = (_remote_ip == "");
    link = new RbLinkSim(0, 0, 0);
    inbox = [];

    // Sin red simulada: se manda YA. (En v0.2 todo pasaba por la cola y
    // salia hasta el siguiente frame: +16 ms de retraso en cada paquete.)
    static send = function(_buf, _size) {
        if (link.lag_ms <= 0 && link.jitter_ms <= 0 && link.loss_pct <= 0) {
            send_raw(_buf, _size);
            return;
        }
        link.push(_buf, _size);
    }
    static send_raw = function(_buf, _size) {
        if (remote_ip == "" || sock < 0) return;   // aun no sabemos a quien mandar
        network_send_udp_raw(sock, remote_ip, remote_port, _buf, _size);
    }
    // Manda lo que la red simulada ya "dejo salir"
    static update = function() {
        var _ready = link.pop_ready();
        for (var i = 0; i < array_length(_ready); i += 1) {
            var _b = buffer_base64_decode(_ready[i]);
            send_raw(_b, buffer_get_size(_b));
            buffer_delete(_b);
        }
    }
    // Llamar desde el evento Async - Networking
    static on_async = function(_map) {
        if (_map[? "id"] != sock) return;
        if (_map[? "type"] != network_type_data) return;
        var _ip = _map[? "ip"];
        var _port = _map[? "port"];
        if (learn_remote) {
            if (remote_ip == "") {
                remote_ip = _ip;
                remote_port = _port;
            } else if (_ip != remote_ip || _port != remote_port) {
                return;   // paquete de un tercero: lo ignoramos
            }
        }
        // El buffer de async_load se borra al terminar el evento: lo copiamos como texto
        array_push(inbox, buffer_base64_encode(_map[? "buffer"], 0, _map[? "size"]));
    }
    static poll = function() {
        var _o = inbox;
        inbox = [];
        return _o;
    }
    static destroy = function() {
        if (sock >= 0) network_destroy(sock);
        sock = -1;
    }
}
