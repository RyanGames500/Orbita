/// @description Respuesta de get_string_async (codigo, contrasena o nombre)
if (async_load[? "id"] != pedir_id) exit;
pedir_id = -1;
if (!async_load[? "status"]) exit;     // le dio a Cancelar
var _txt = string(async_load[? "result"]);

switch (pedir_que) {
	case "codigo":
		if (_txt != "") unirse(string_upper(_txt), "");
	break;
	case "clave_unirse":
		unirse(unirse_a, _txt);
	break;
	case "nombre":
		if (_txt != "") c_nombre = string_copy(_txt, 1, 30);
	break;
	case "clave_crear":
		c_clave = string_copy(_txt, 1, 16);
	break;
}
