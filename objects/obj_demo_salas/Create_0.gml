/// @description Demo de salas personalizadas (estilo Free Fire): buscar, crear con contrasena y lobby
// Se abre y cierra con la tecla L (ver obj_demo). Todo se dibuja en el Draw GUI.
// Nota: la fuente por defecto no tiene tildes, por eso los textos van sin acentos.

pantalla = "lista";      // "lista" | "crear" | "lobby"
salas = [];              // lo que devuelve orb_list_rooms
aviso = "";              // mensaje corto abajo
aviso_t = 0;
refrescar = 0;           // cuenta para pedir la lista de salas cada 2 s
pedir_id = -1;           // id del get_string_async que estamos esperando
pedir_que = "";          // "codigo" | "clave_unirse" | "nombre" | "clave_crear"
unirse_a = "";           // sala a la que se quiere entrar
mi_clave = "";           // la contrasena de la sala que creaste (para mostrarla y compartirla)

// Formulario de "Crear sala"
modos = ["1 vs 1", "2 vs 2", "4 vs 4", "Todos"];
mapas = ["Bosque", "Desierto", "Ciudad", "Arena"];
c_nombre = "Sala de " + obj_demo.nombre;
c_modo = 2;
c_mapa = 0;
c_max = 8;
c_clave = "";
c_privada = false;

avisar = function(_txt) { aviso = _txt; aviso_t = 240; };

// Botón de pantalla: lo dibuja y devuelve true si le hicieron clic
boton = function(_x1, _y1, _x2, _y2, _txt, _relleno, _borde, _color_txt) {
	var _mx = device_mouse_x_to_gui(0), _my = device_mouse_y_to_gui(0);
	var _encima = point_in_rectangle(_mx, _my, _x1, _y1, _x2, _y2);
	draw_roundrect_colour_ext(_x1, _y1, _x2, _y2, 14, 14, _relleno, _relleno, false);
	draw_roundrect_colour_ext(_x1, _y1, _x2, _y2, 14, 14, _encima ? c_white : _borde, _encima ? c_white : _borde, true);
	draw_set_halign(fa_center); draw_set_valign(fa_middle);
	draw_set_colour(_color_txt);
	draw_text((_x1 + _x2) / 2, (_y1 + _y2) / 2, _txt);
	draw_set_halign(fa_left); draw_set_valign(fa_top);
	return _encima && mouse_check_button_pressed(mb_left);
};

// Entrar a una sala: si pide contrasena, la pregunta y vuelve a intentar
unirse = function(_sala, _clave) {
	unirse_a = _sala;
	orb_join_room(_sala, 0, function(_ok, _r) {
		if (_ok) { pantalla = "lobby"; mi_clave = ""; avisar("Entraste a " + string(_r)); return; }
		if (_r == "wrong_password") {
			pedir_que = "clave_unirse";
			pedir_id = get_string_async("Contrasena de la sala " + unirse_a + ":", "");
		} else if (_r == "room_locked") avisar("La partida ya empezo (sala cerrada)");
		else if (_r == "room_full") avisar("La sala esta llena");
		else avisar("No se pudo entrar: " + string(_r));
	}, _clave);
};

// Cuando el host inicia la partida, se cierra esta pantalla para todos
orb_on("demo_empezar", function(_d, _from) {
	avisar("La partida empezo!");
	instance_destroy();
});
// Datos de la sala cambiados por el host
orb_on(ORB_EV_ROOM_PROPS, function(_d, _from) {
	if (_d.locked) avisar("El host cerro la sala");
});

orb_list_rooms(function(_ok, _lista) { if (_ok) salas = _lista; });
