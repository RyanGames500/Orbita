// ============================================================
// REBOBINA - Configuracion general del motor de rollback (v0.6)
// ============================================================
// Este script corre UNA vez al iniciar el juego (codigo fuera de funciones).

// ---- Constantes del motor ----
#macro RB_RING        128    // tamano de los buffers circulares (en frames)
#macro RB_CHK_RING    256    // buffer circular de checksums
#macro RB_MAX_PRED    8      // maximo de frames que adivinamos (= rollback maximo)
#macro RB_WARN_MS     1000   // sin paquetes: aviso pequeno "Esperando al oponente..."
#macro RB_WARN2_MS    4000   // sin paquetes: cartel al centro con cuenta regresiva
#macro RB_TIMEOUT_MS  15000  // sin paquetes: fin de la partida
#macro RB_MAGIC       21058  // 0x5242 "RB": firma para ignorar paquetes ajenos

// ---- Tipos de paquete ----
#macro RB_PKT_HELLO   1      // "hola, aqui estoy" (lleva mi hora para medir ping)
#macro RB_PKT_PONG    2      // respuesta al hola (devuelve la hora recibida)
#macro RB_PKT_START   3      // el host dice: "empezamos en X ms" + semilla + delay
#macro RB_PKT_INPUT   4      // inputs + ack + checksums (el paquete del juego)

// ---- Tiempo fijo ----
#macro RB_FPS         60
#macro RB_FRAME_SEC   (1 / 60)
#macro RB_MAX_TICKS   4      // maximo de ticks de simulacion por Step (si la PC se atrasa)

// ---- Bugs de demostracion (NUNCA activos en un juego real) ----
global.rb_demo_bug_random = false;   // F8
global.rb_demo_bug_copy = false;     // F11

// ---- Configuracion editable ----
global.rb_cfg = {
    input_delay    : 2,             // frames de retraso de input (igual en ambos, lo decide el host). Es el MINIMO
    input_delay_max : 6,            // con ping alto el host lo sube solo hasta aqui (6 = 100 ms)
    start_delay_ms : 600,           // cuanto espera el host antes de arrancar la partida

    // Red UDP
    host_ip     : "127.0.0.1",      // IP por defecto. Se puede escribir en el menu (tecla 3) y se recuerda
    host_port   : 7000,             // puerto UDP del host
    client_port : 7001,             // puerto UDP del cliente (distinto para poder probar en 1 PC)

    // Red simulada (se puede cambiar en vivo con F1..F6)
    // Se aplica a los paquetes que SALEN de esta sesion.
    sim_lag_ms    : 0,              // modo UDP
    sim_jitter_ms : 0,
    sim_loss_pct  : 0,
    local_lag_ms    : 50,           // modo local (una ventana): lag por direccion
    local_jitter_ms : 10,
    local_loss_pct  : 5
};
