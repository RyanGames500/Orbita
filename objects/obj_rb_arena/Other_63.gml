/// @description Respuesta de get_string_async (contrasena o codigo)
if (async_load[? "id"] != pedir_id) exit;
pedir_id = -1;
if (!async_load[? "status"]) exit;     // le dio a Cancelar
var _txt = string(async_load[? "result"]);

switch (pedir_que) {
    case "clave_crear":
        crear_sala(string_copy(_txt, 1, 16));   // vacio = sala sin contrasena
    break;
    case "codigo":
        if (_txt != "") unirse(string_upper(_txt), "");
    break;
    case "clave_unirse":
        unirse(unirse_a, _txt);
    break;
}
