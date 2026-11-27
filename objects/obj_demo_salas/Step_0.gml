/// @description Pedir la lista de salas cada 2 segundos
if (aviso_t > 0) aviso_t -= 1;

if (pantalla == "lista") {
	refrescar -= 1;
	if (refrescar <= 0) {
		refrescar = game_get_speed(gamespeed_fps) * 2;
		orb_list_rooms(function(_ok, _lista) { if (_ok) salas = _lista; });
	}
}

// Si por algo saliste de la sala (te expulsaron, se cayo el internet...), volver a la lista
// (si solo se cayo el internet, Orbita te devuelve a tu lugar: no cambiar de pantalla mientras reconecta)
if (pantalla == "lobby" && orb_is_connected() && orb_room() == "") pantalla = "lista";

if (keyboard_check_pressed(vk_escape)) {
	if (pantalla == "crear") pantalla = "lista";
	else instance_destroy();
}
