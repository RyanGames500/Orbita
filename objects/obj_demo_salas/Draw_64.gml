/// @description Dibujar la pantalla de salas
var _gw = display_get_gui_width(), _gh = display_get_gui_height();
var _w = min(900, _gw - 40), _h = min(560, _gh - 60);
var _x = (_gw - _w) / 2, _y = (_gh - _h) / 2;
var _fondo = make_colour_rgb(15, 21, 48), _borde = make_colour_rgb(44, 54, 87), _acento = make_colour_rgb(94, 230, 208);
var _gris = make_colour_rgb(147, 160, 189), _oro = make_colour_rgb(242, 200, 121), _boton = make_colour_rgb(23, 32, 64);

// Fondo oscuro y ventana
draw_set_alpha(0.6); draw_set_colour(c_black); draw_rectangle(0, 0, _gw, _gh, false); draw_set_alpha(1);
draw_roundrect_colour_ext(_x, _y, _x + _w, _y + _h, 24, 24, _fondo, _fondo, false);
draw_roundrect_colour_ext(_x, _y, _x + _w, _y + _h, 24, 24, _borde, _borde, true);
draw_set_halign(fa_left); draw_set_valign(fa_top);

// ===================== LISTA DE SALAS =====================
if (pantalla == "lista") {
	draw_set_colour(c_white);
	draw_text_transformed(_x + 24, _y + 22, "SALAS PERSONALIZADAS", 1.6, 1.6, 0);
	if (boton(_x + _w - 360, _y + 18, _x + _w - 196, _y + 58, "Unirse con codigo", _boton, _borde, c_white)) {
		pedir_que = "codigo";
		pedir_id = get_string_async("Codigo de la sala:", "");
	}
	if (boton(_x + _w - 184, _y + 18, _x + _w - 24, _y + 58, "+ CREAR SALA", _acento, _acento, c_black)) pantalla = "crear";

	var _fy = _y + 80;
	if (array_length(salas) == 0) {
		draw_set_colour(_gris);
		draw_text(_x + 24, _fy + 10, "No hay salas publicas. Crea una o entra con un codigo.");
	}
	for (var i = 0; i < min(array_length(salas), 7); i++) {
		var _s = salas[i];
		var _p = is_struct(_s[$ "props"]) ? _s.props : {};
		var _ry = _fy + i * 58;
		draw_roundrect_colour_ext(_x + 20, _ry, _x + _w - 20, _ry + 50, 12, 12, _boton, _boton, false);
		draw_set_colour(_s[$ "has_pw"] == true ? _oro : _acento);
		draw_text(_x + 34, _ry + 16, (_s[$ "has_pw"] == true) ? "[clave]" : "[abierta]");
		draw_set_colour(c_white);
		draw_text(_x + 120, _ry + 8, string(_p[$ "nombre"] ?? _s.id));
		draw_set_colour(_gris);
		draw_text(_x + 120, _ry + 27, "ID " + string(_s.id));
		draw_text(_x + 380, _ry + 16, string(_p[$ "mapa"] ?? "-") + "   " + string(_p[$ "modo"] ?? ""));
		draw_set_colour(c_white);
		var _llena = (_s.max > 0 && _s.players >= _s.max) || (_s[$ "locked"] == true);
		draw_text(_x + _w - 220, _ry + 16, string(_s.players) + ((_s.max > 0) ? "/" + string(_s.max) : ""));
		if (_llena) {
			draw_set_colour(_gris); draw_text(_x + _w - 130, _ry + 16, (_s[$ "locked"] == true) ? "En juego" : "Llena");
		} else if (boton(_x + _w - 140, _ry + 8, _x + _w - 32, _ry + 42, "Unirse", _boton, _acento, c_white)) {
			if (_s[$ "has_pw"] == true) {
				unirse_a = _s.id;
				pedir_que = "clave_unirse";
				pedir_id = get_string_async("Contrasena de la sala " + string(_s.id) + ":", "");
			} else unirse(_s.id, "");
		}
	}
}

// ===================== CREAR SALA =====================
else if (pantalla == "crear") {
	draw_set_colour(c_white);
	draw_text_transformed(_x + 24, _y + 22, "CREAR SALA", 1.6, 1.6, 0);
	if (boton(_x + _w - 70, _y + 18, _x + _w - 24, _y + 58, "X", _boton, _borde, c_white)) pantalla = "lista";

	var _cx = _x + 24, _cy = _y + 80;
	draw_set_colour(_gris); draw_text(_cx, _cy, "Nombre");
	if (boton(_cx, _cy + 20, _x + _w - 24, _cy + 56, c_nombre + "   (clic para cambiar)", make_colour_rgb(7, 10, 18), _borde, c_white)) {
		pedir_que = "nombre";
		pedir_id = get_string_async("Nombre de la sala:", c_nombre);
	}

	_cy += 74;
	draw_set_colour(_gris); draw_text(_cx, _cy, "Modo");
	var _bw = (_w - 48 - 30) / 4;
	for (var m = 0; m < 4; m++) {
		var _bx = _cx + m * (_bw + 10), _sel = (c_modo == m);
		if (boton(_bx, _cy + 20, _bx + _bw, _cy + 56, modos[m], _sel ? _boton : _fondo, _sel ? _acento : _borde, c_white)) c_modo = m;
	}

	_cy += 74;
	draw_set_colour(_gris); draw_text(_cx, _cy, "Mapa");
	for (var k = 0; k < 4; k++) {
		var _bx2 = _cx + k * (_bw + 10), _sel2 = (c_mapa == k);
		if (boton(_bx2, _cy + 20, _bx2 + _bw, _cy + 56, mapas[k], _sel2 ? _boton : _fondo, _sel2 ? _acento : _borde, c_white)) c_mapa = k;
	}

	_cy += 74;
	draw_set_colour(_gris); draw_text(_cx, _cy, "Jugadores maximo");
	if (boton(_cx, _cy + 20, _cx + 44, _cy + 56, "-", _boton, _borde, c_white)) c_max = max(2, c_max - 1);
	draw_set_colour(c_white); draw_set_halign(fa_center); draw_text(_cx + 72, _cy + 30, string(c_max)); draw_set_halign(fa_left);
	if (boton(_cx + 100, _cy + 20, _cx + 144, _cy + 56, "+", _boton, _borde, c_white)) c_max = min(16, c_max + 1);

	draw_set_colour(_gris); draw_text(_cx + 220, _cy, "Contrasena");
	if (boton(_cx + 220, _cy + 20, _cx + 460, _cy + 56, (c_clave == "") ? "Sin contrasena (clic)" : ("Clave: " + c_clave), _boton, (c_clave == "") ? _borde : _oro, (c_clave == "") ? _gris : _oro)) {
		pedir_que = "clave_crear";
		pedir_id = get_string_async("Contrasena (vacio = sin contrasena):", c_clave);
	}

	draw_set_colour(_gris); draw_text(_cx + 500, _cy, "Privada (no sale en la lista)");
	if (boton(_cx + 500, _cy + 20, _cx + 620, _cy + 56, c_privada ? "SI" : "NO", c_privada ? _boton : _fondo, c_privada ? _acento : _borde, c_white)) c_privada = !c_privada;

	if (boton(_x + 24, _y + _h - 70, _x + _w - 24, _y + _h - 22, "CREAR SALA", _acento, _acento, c_black)) {
		mi_clave = c_clave;
		orb_create_room({
			max: c_max,
			password: c_clave,
			private: c_privada,
			props: { nombre: c_nombre, modo: modos[c_modo], mapa: mapas[c_mapa] }
		}, function(_ok, _r) {
			if (_ok) { pantalla = "lobby"; avisar("Sala creada: " + string(_r)); }
			else avisar("No se pudo crear: " + string(_r));
		});
	}
}

// ===================== DENTRO DE LA SALA (LOBBY) =====================
else if (pantalla == "lobby") {
	var _p = orb_room_props();
	if (!orb_is_connected()) {
		draw_set_colour(_oro);
		draw_text(_x + 24, _y + _h - 100, "Se cayo la conexion... volviendo a tu lugar");
	}
	draw_set_colour(c_white);
	draw_text_transformed(_x + 24, _y + 20, string(_p[$ "nombre"] ?? orb_room()), 1.5, 1.5, 0);
	draw_set_colour(_gris);
	var _info = string(_p[$ "modo"] ?? "") + "   " + string(_p[$ "mapa"] ?? "") + "   " + string(orb_player_count() + 1) + ((orb_room_max() > 0) ? "/" + string(orb_room_max()) : "");
	if (orb_room_locked()) _info += "   [CERRADA]";
	draw_text(_x + 24, _y + 54, _info);

	// ID y contrasena para compartir
	draw_set_colour(_gris); draw_text(_x + _w - 380, _y + 18, "ID DE SALA");
	draw_set_colour(c_white); draw_text_transformed(_x + _w - 380, _y + 36, orb_room(), 1.4, 1.4, 0);
	if (mi_clave != "") {
		draw_set_colour(_gris); draw_text(_x + _w - 230, _y + 18, "CONTRASENA");
		draw_set_colour(_oro); draw_text_transformed(_x + _w - 230, _y + 36, mi_clave, 1.4, 1.4, 0);
	}
	if (boton(_x + _w - 110, _y + 22, _x + _w - 24, _y + 58, "Copiar", _boton, _borde, c_white)) {
		clipboard_set_text("Sala " + orb_room() + ((mi_clave != "") ? "  clave " + mi_clave : ""));
		avisar("Copiado");
	}

	// Equipos: puesto par = rojo, impar = azul
	var _ids = orb_players();
	array_push(_ids, orb_my_id());
	var _tw = (_w - 48 - 20) / 2;
	var _rojo = make_colour_rgb(255, 138, 122), _azul = make_colour_rgb(127, 176, 255);
	for (var t = 0; t < 2; t++) {
		var _tx = _x + 24 + t * (_tw + 20), _ty = _y + 90;
		draw_roundrect_colour_ext(_tx, _ty, _tx + _tw, _ty + 320, 16, 16, _boton, _boton, false);
		draw_set_colour(t == 0 ? _rojo : _azul);
		draw_text(_tx + 16, _ty + 12, (t == 0) ? "EQUIPO ROJO" : "EQUIPO AZUL");
		var _n = 0;
		for (var j = 0; j < array_length(_ids); j++) {
			var _pid = _ids[j];
			var _slot = orb_player_slot(_pid);
			if (_slot < 0 || (_slot mod 2) != t) continue;
			var _st = orb_player_state(_pid);
			var _nombre = (_pid == orb_my_id()) ? obj_demo.nombre + " (tu)" : string(_st[$ "name"] ?? ("Jugador " + string(_pid)));
			var _py = _ty + 44 + _n * 44;
			draw_roundrect_colour_ext(_tx + 12, _py, _tx + _tw - 12, _py + 36, 10, 10, _fondo, _fondo, false);
			if (_pid != orb_my_id() && orb_player_away(_pid)) _nombre += "  (reconectando...)";
			draw_set_colour(c_white); draw_text(_tx + 26, _py + 10, _nombre);
			if (_pid == orb_host_id()) { draw_set_colour(_oro); draw_text(_tx + _tw - 80, _py + 10, "HOST"); }
			_n += 1;
		}
		if (_n == 0) { draw_set_colour(_gris); draw_text(_tx + 16, _ty + 50, "Esperando jugadores..."); }
	}

	// Botones de abajo
	if (boton(_x + 24, _y + _h - 66, _x + 164, _y + _h - 22, "Salir", _fondo, _borde, c_white)) {
		orb_join_room("demo");   // volver a la sala general de la demo
		mi_clave = "";
		pantalla = "lista";
	}
	if (orb_is_host()) {
		if (boton(_x + 176, _y + _h - 66, _x + 356, _y + _h - 22, orb_room_locked() ? "Abrir sala" : "Cerrar sala", _boton, _borde, c_white)) {
			orb_lock_room(!orb_room_locked());
		}
		if (boton(_x + _w - 284, _y + _h - 70, _x + _w - 24, _y + _h - 18, "INICIAR PARTIDA", _acento, _acento, c_black)) {
			orb_lock_room(true);                 // ya nadie mas puede entrar
			orb_send_all("demo_empezar", {});    // a todos (incluido tu): cerrar esta pantalla
		}
	} else {
		draw_set_colour(_gris);
		draw_text(_x + _w - 300, _y + _h - 52, "Esperando a que el host inicie...");
	}
}

// Aviso de abajo
if (aviso_t > 0) {
	draw_set_colour(_oro);
	draw_set_halign(fa_center);
	draw_text(_x + _w / 2, _y + _h + 10, aviso);
	draw_set_halign(fa_left);
}
draw_set_colour(_gris);
draw_text(_x + 24, _y + _h + 10, "L o ESC: cerrar");
draw_set_colour(c_white);
