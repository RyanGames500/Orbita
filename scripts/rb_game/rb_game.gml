// ============================================================
// REBOBINA - El "contrato" entre el motor y tu juego
// ============================================================
// El motor no sabe que juego corre. Tu juego le entrega un struct
// con estas funciones (mira cq_game() en cq_sim como ejemplo):
//
//   players   : 2                        cantidad de jugadores: 2 (RbSession) o hasta 4 (RbSessionMulti)
//   create    : function(semilla, [jugadores]) -> estado nuevo (struct). RbSessionMulti
//                                        tambien pasa cuantos juegan (un juego de 4 se puede jugar entre 2 o 3)
//   copy_into : function(destino, origen)   copia TODO el estado, campo por campo
//   step      : function(estado, inputs)    avanza 1 frame. inputs = [byte_j1, byte_j2, ...] (uno por jugador)
//   checksum  : function(estado)         -> entero (huella del estado)
//   describe  : function(estado)         -> texto legible (para los archivos de desync)
//   corrupt   : function(estado)            OPCIONAL: cambia algo a proposito (prueba F9)
//
// Reglas que tu juego debe cumplir:
//   - step solo puede depender de (estado, inputs). Nada de teclado, random,
//     current_time, alarmas, instancias ni fisica adentro.
//   - copy_into no debe crear structs nuevos: copia DENTRO del destino.
//   - Todo lo que cambia en step debe estar en copy_into y en checksum.

// _max: cuantos jugadores aguanta quien lo llama (RbSession = 2, RbSessionMulti y el synctest = 4)
function rb_game_check(_g, _max = 2) {
    var _need = ["create", "copy_into", "step", "checksum", "describe"];
    var _missing = "";
    for (var i = 0; i < array_length(_need); i += 1) {
        if (!is_callable(_g[$ _need[i]])) _missing += " " + _need[i];
    }
    var _p = _g[$ "players"];
    if (!is_numeric(_p) || _p < 2 || _p > _max) _missing += " players(de 2 a " + string(_max) + ")";
    if (_missing != "") {
        show_error("REBOBINA: al juego le falta:" + _missing, true);
    }
}
