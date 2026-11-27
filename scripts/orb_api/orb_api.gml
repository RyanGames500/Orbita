// ======================================================
// ÓRBITA - Funciones para tu juego
// ======================================================

// ---------------- Conexión ----------------

/// Conecta al servidor (crea obj_orb si no existe). Llámala una vez al iniciar el juego.
function orb_connect() {
	__orb_init();
	if (!instance_exists(obj_orb)) {
		instance_create_depth(0, 0, 0, obj_orb);
	} else if (__ORB.status == "off") {
		__ORB.manual_off = false;
		__ORB.fatal = false;
		__orb_open();
	}
}

/// Se desconecta y no reintenta.
function orb_disconnect() {
	__orb_init();
	__ORB.manual_off = true;
	__ORB.want_room = "";
	if (__ORB.status == "connected") __orb_send({ t: "bye" });
	__orb_connection_lost("manual");
}

function orb_is_connected() { __orb_init(); return __ORB.status == "connected"; }
/// "off" | "connecting" | "connected"
function orb_status()       { __orb_init(); return __ORB.status; }
function orb_my_id()        { __orb_init(); return __ORB.my_id; }
/// Ping en milisegundos (-1 si no se sabe)
function orb_ping()         { __orb_init(); return __ORB.ping; }

// ---------------- Salas ----------------

/// Entra a una sala. _max = máximo de jugadores (0 = sin límite; solo cuenta si la sala es nueva).
/// _password = contraseña de la sala (si la tiene). Si la sala no existe y pones contraseña, se crea con esa contraseña.
/// _callback(ok, sala_o_error)  errores posibles: "room_full", "wrong_password", "room_locked"
function orb_join_room(_room, _max = 0, _callback = undefined, _password = "") {
	__orb_init();
	__ORB.want_room_max = _max;
	__ORB.want_room_pw = string(_password);
	if (__ORB.status != "connected") {
		__ORB.want_room = string(_room);
		// Se unirá sola al conectarse (y entonces llamará al callback)
		__ORB.want_room_cb = _callback;
		return;
	}
	__orb_request("join", { rm: string(_room), mx: _max, pw: string(_password) }, _callback);
}

/// Crea una sala nueva y entra de host. Todo es opcional:
///   { code: "MISALA", max: 4, password: "1234", private: true, props: { nombre: "...", mapa: "...", modo: "..." } }
/// Sin "code" el servidor inventa un código de 6 letras (ej. "K7QZ2M").
/// _callback(ok, codigo_o_error)  errores posibles: "room_exists"
function orb_create_room(_options = {}, _callback = undefined) {
	__orb_init();
	var _o = is_struct(_options) ? _options : {};
	var _pw = is_string(_o[$ "password"]) ? _o[$ "password"] : "";
	__ORB.want_room_pw = _pw;
	__ORB.want_room_max = is_numeric(_o[$ "max"]) ? _o[$ "max"] : 0;
	__orb_request("room_create", {
		rm:      is_string(_o[$ "code"]) ? _o[$ "code"] : "",
		mx:      __ORB.want_room_max,
		pw:      _pw,
		private: (_o[$ "private"] == true),
		props:   is_struct(_o[$ "props"]) ? _o[$ "props"] : {}
	}, _callback);
}

// Datos de tu sala actual
function orb_room_props()        { __orb_init(); return __ORB.room_props; }    // struct (nombre, mapa, modo...)
function orb_room_locked()       { __orb_init(); return __ORB.room_locked; }   // true = nadie más puede entrar
function orb_room_has_password() { __orb_init(); return __ORB.room_has_pw; }
function orb_room_private()      { __orb_init(); return __ORB.room_private; }  // true = no sale en orb_list_rooms
function orb_room_max()          { __orb_init(); return __ORB.room_max; }      // 0 = sin límite

/// (Solo el host) Cambia datos de la sala. Se mezclan con los que ya tenía; pon un dato en undefined para borrarlo.
/// Todos los de la sala reciben ORB_EV_ROOM_PROPS. _callback(ok, error)  error posible: "not_host"
function orb_set_room_props(_props, _callback = undefined) {
	__orb_init();
	__orb_request("room_set", { props: _props }, _callback);
}

/// (Solo el host) Cierra o abre la sala. Cerrada, nadie más puede entrar (por ejemplo, cuando empieza la partida).
function orb_lock_room(_locked, _callback = undefined) {
	__orb_init();
	__orb_request("room_set", { locked: (_locked == true) }, _callback);
}

/// (Solo el host) Pone o cambia la contraseña. "" la quita. Los que ya están adentro se quedan.
function orb_set_room_password(_password, _callback = undefined) {
	__orb_init();
	__orb_request("room_set", { pw: string(_password) }, _callback);
}

/// (Solo el host) Privada = no sale en orb_list_rooms (solo entra quien sabe el código).
function orb_set_room_private(_private, _callback = undefined) {
	__orb_init();
	__orb_request("room_set", { private: (_private == true) }, _callback);
}

/// Sale de la sala actual (o de la cola de búsqueda).
function orb_leave_room(_callback = undefined) {
	__orb_init();
	__ORB.want_room = "";
	__orb_request("leave", {}, _callback);
}

function orb_room()      { __orb_init(); return __ORB.cur_room; }     // "" si no estás en una sala
function orb_slot()      { __orb_init(); return __ORB.slot; }     // tu puesto en la sala (0, 1, 2...) -> equipo = orb_slot() mod 2
function orb_host_id()   { __orb_init(); return __ORB.host; }
function orb_is_host()   { __orb_init(); return __ORB.host != -1 && __ORB.host == __ORB.my_id; }

/// Saca a un jugador de la sala (solo funciona si eres el host).
function orb_kick(_player) {
	__orb_init();
	var _m = { t: "kick" };
	_m[$ "id"] = _player;
	__orb_send(_m);
}

/// _callback(ok, lista)  lista = [{ id, players, max, props, locked, has_pw }, ...]   (las privadas no salen)
function orb_list_rooms(_callback) { __orb_init(); __orb_request("rooms", {}, _callback); }

/// _callback(ok, lista_de_ids)
function orb_room_players(_room, _callback) { __orb_init(); __orb_request("players", { rm: string(_room) }, _callback); }

// ---------------- Partida rápida ----------------

/// Busca partida de _size jugadores. Mientras busca llega el evento ORB_EV_QUEUE { count, size }.
/// Cuando se completa, entras solo a la sala (evento ORB_EV_ROOM).
function orb_matchmake(_size, _mode = "default", _callback = undefined) {
	__orb_init();
	__ORB.want_room = "";
	__orb_request("mm", { size: _size, mode: string(_mode) }, _callback);
}

function orb_matchmake_cancel() {
	__orb_init();
	__ORB.in_queue = false;
	__orb_request("mm_cancel", {}, undefined);
}

function orb_in_queue()    { __orb_init(); return __ORB.in_queue; }
function orb_queue_count() { __orb_init(); return __ORB.queue_count; }

// ---------------- Tu estado ----------------
// Pon en global.orb_state lo que los demás deben ver de ti. Se manda solo, únicamente si cambió.
//     global.orb_state = orb_state_from(id);
//     global.orb_state.nombre = "Ana";

/// Copia de una instancia las variables visibles (x, y, sprite, escala, ángulo, color, alpha, visible).
function orb_state_from(_inst) {
	var _s = {};
	if (!instance_exists(_inst)) return _s;
	var _vars = ORB_DEFAULT_SYNC;
	for (var i = 0; i < array_length(_vars); i++) {
		_s[$ _vars[i]] = variable_instance_get(_inst, _vars[i]);
	}
	return _s;
}

/// Datos que el servidor puso para ti (scripts.js -> api.setPlayerData)
function orb_my_data() { __orb_init(); return __ORB.my_data; }

// ---------------- Otros jugadores ----------------

/// Lista de ids de los otros jugadores de tu sala.
function orb_players() {
	__orb_init();
	var _out = [];
	var _keys = variable_struct_get_names(__ORB.players);
	for (var i = 0; i < array_length(_keys); i++) array_push(_out, __ORB.players[$ _keys[i]].pid);
	return _out;
}

function orb_player_count() { __orb_init(); return array_length(variable_struct_get_names(__ORB.players)); }

/// Instancia que representa a ese jugador (noone si no existe).
function orb_player_instance(_player) {
	__orb_init();
	var _pl = __ORB.players[$ string(_player)];
	if (!is_struct(_pl) || !instance_exists(_pl.inst)) return noone;
	return _pl.inst;
}

/// Su global.orb_state (struct vacío si no existe)
function orb_player_state(_player) {
	__orb_init();
	var _pl = __ORB.players[$ string(_player)];
	return is_struct(_pl) ? _pl.s : {};
}

function orb_player_slot(_player) {
	__orb_init();
	var _pl = __ORB.players[$ string(_player)];
	if (is_struct(_pl)) return _pl.slot;
	return (_player == __ORB.my_id) ? __ORB.slot : -1;
}

/// true si a ese jugador se le cayó el internet y el servidor le está guardando el lugar (unos segundos)
function orb_player_away(_player) {
	__orb_init();
	var _pl = __ORB.players[$ string(_player)];
	return is_struct(_pl) ? _pl.away : false;
}

/// Datos que el servidor puso para ese jugador
function orb_player_data(_player) {
	__orb_init();
	if (_player == __ORB.my_id) return __ORB.my_data;
	var _pl = __ORB.players[$ string(_player)];
	return is_struct(_pl) ? _pl.pd : {};
}

/// Crear o no las instancias de los demás (ponlo en false en el menú, por ejemplo).
function orb_spawn_views(_enabled) {
	__orb_init();
	__ORB.spawn_views = _enabled;
	if (!_enabled) __orb_destroy_views();
}

// ---------------- Entidades (balas, cajas, efectos...) ----------------
// Haz que tu objeto tenga como padre a obj_orb_entity y aparecerá en la pantalla de los demás.
// En su Create llama event_inherited() y, si quieres, cambia:
//     orb_sync  = ["x", "y", "image_angle"];   // qué variables copiar
//     orb_props = { dano: 10 };                // datos extra (los demás los ven en orb_props)

/// Qué objeto usar en los demás para las entidades de cierto tipo.
/// Ejemplo: orb_entity_view("obj_bala", obj_bala_remota)
function orb_entity_view(_object_name, _view_object) {
	__orb_init();
	__ORB.entity_views[$ string(_object_name)] = _view_object;
}

// ---------------- Eventos ----------------

/// Escucha un evento. _fn(data, from)   from = id del que lo mandó (-1 = servidor o sistema)
/// Si la misma instancia vuelve a llamar orb_on con el mismo nombre, se reemplaza (no se duplica).
function orb_on(_name, _fn) {
	__orb_init();
	var _list = __ORB.handlers[$ _name];
	if (!is_array(_list)) _list = [];
	var _owner = is_method(_fn) ? method_get_self(_fn) : undefined;
	var _new = [];
	for (var i = 0; i < array_length(_list); i++) {
		var _f = _list[i];
		if (!__orb_fn_alive(_f)) continue;
		var _o = is_method(_f) ? method_get_self(_f) : undefined;
		if (!is_undefined(_owner) && !is_struct(_owner) && _o == _owner) continue; // reemplazar
		array_push(_new, _f);
	}
	array_push(_new, _fn);
	__ORB.handlers[$ _name] = _new;
}

/// Deja de escuchar un evento (todas las funciones con ese nombre).
function orb_off(_name) {
	__orb_init();
	variable_struct_remove(__ORB.handlers, _name);
}

/// Manda un evento a un jugador.
function orb_send(_player, _name, _data = {}) {
	__orb_init();
	return __orb_send({ t: "ev", to: _player, n: string(_name), d: _data });
}

/// Manda un evento a todos los de tu sala (menos a ti).
function orb_send_room(_name, _data = {}) {
	__orb_init();
	return __orb_send({ t: "ev", to: "room", n: string(_name), d: _data });
}

/// Manda un evento a todos los de tu sala (incluido tú).
function orb_send_all(_name, _data = {}) {
	__orb_init();
	return __orb_send({ t: "ev", to: "all", n: string(_name), d: _data });
}

/// Manda un evento al servidor (scripts.js -> onEvent). Sin respuesta.
function orb_send_server(_name, _data = {}) {
	__orb_init();
	return __orb_send({ t: "sev", n: string(_name), d: _data });
}

/// Pregunta al servidor (scripts.js -> onRequest). _callback(ok, respuesta)
function orb_request_server(_name, _data, _callback) {
	__orb_init();
	__orb_request("server", { n: string(_name), d: _data }, _callback);
}

// ---------------- Base de datos ----------------
// Los datos quedan en el servidor, una base de datos por proyecto (todas las versiones la comparten).
// Colecciones "mi_...": cada jugador con cuenta solo lee y escribe lo suyo (usa "" como clave).

/// _callback(ok, valor)   si no existe: ok = false, valor = "not_found"
function orb_db_get(_collection, _key, _callback) {
	__orb_init();
	__orb_request("db_get", { c: string(_collection), k: string(_key) }, _callback);
}

/// Guarda (reemplaza) un valor: número, texto, array o struct. _callback(ok, "")
function orb_db_set(_collection, _key, _value, _callback = undefined) {
	__orb_init();
	__orb_request("db_set", { c: string(_collection), k: string(_key), v: _value }, _callback);
}

/// Mezcla campos en un struct guardado (crea el documento si no existe). _callback(ok, struct_resultante)
function orb_db_merge(_collection, _key, _struct, _callback = undefined) {
	__orb_init();
	__orb_request("db_merge", { c: string(_collection), k: string(_key), v: _struct }, _callback);
}

function orb_db_delete(_collection, _key, _callback = undefined) {
	__orb_init();
	__orb_request("db_delete", { c: string(_collection), k: string(_key) }, _callback);
}

/// _callback(ok, claves)   con _collection = "" devuelve las colecciones
function orb_db_list(_collection, _callback) {
	__orb_init();
	__orb_request("db_list", { c: string(_collection) }, _callback);
}

// ---------------- Objetos del mundo (persistentes) ----------------
// Siguen existiendo en la sala aunque todos se vayan. Aparecen como ORB_WORLD_OBJECT con orb_props.

/// _callback(ok, id_del_objeto)
function orb_world_create(_props, _callback = undefined) {
	__orb_init();
	__orb_request("world_create", { p: _props }, _callback);
}

function orb_world_edit(_world_id, _props) {
	__orb_init();
	var _m = { t: "world_edit", p: _props };
	_m[$ "id"] = _world_id;
	__orb_send(_m);
}

function orb_world_destroy(_world_id) {
	__orb_init();
	var _m = { t: "world_destroy" };
	_m[$ "id"] = _world_id;
	__orb_send(_m);
}

// ---------------- Extras ----------------

/// _callback(ok, milisegundos_unix)
function orb_server_time(_callback) { __orb_init(); __orb_request("time", {}, _callback); }

/// IA en el servidor. _messages = [{ role: "system"|"user"|"assistant", content: "texto" }, ...]
/// _callback(ok, texto_o_error)
function orb_ai(_messages, _temperature, _callback) {
	__orb_init();
	__orb_request("ai", { msgs: _messages, temp: _temperature }, _callback);
}

/// Manda un mensaje a un canal de Discord (el servidor necesita DISCORD_BOT_TOKEN y DISCORD_GUILD_ID).
function orb_discord_send(_channel_id, _text, _callback = undefined) {
	__orb_init();
	__orb_request("discord", { ch: string(_channel_id), msg: string(_text) }, _callback);
}

// ---------------- Cuenta del jugador ----------------
// Con cuenta, el jugador tiene un id fijo (orb_me()) que sirve para guardar su progreso,
// y puede usar colecciones "mi_..." donde nadie más puede leer ni escribir.
// El token se guarda solo en "orbita.ini": al volver a abrir el juego entra solo a su cuenta.

/// Entra como invitado (sin registrarse). Si en esta PC ya tenía cuenta, vuelve a la misma.
/// Se puede llamar antes de conectar. _callback(ok, datos)  datos = { uid, name, user, guest }
function orb_login_guest(_callback = undefined) {
	__orb_init();
	if (__ORB.status != "connected") {
		__ORB.auth_want = true;
		__ORB.auth_cb = _callback;
		return;
	}
	if (__ORB.uid != "") {
		__orb_call(_callback, true, { uid: __ORB.uid, name: __ORB.name });
		return;
	}
	if (__ORB.auth_token != "") {
		__orb_request("auth_resume", { token: __ORB.auth_token }, method({ cb: _callback }, function(_ok, _d) {
			if (_ok) {
				__orb_auth_done(true, _d, cb);
				return;
			}
			if (is_string(_d)) {
				if (_d == "bad_token") {
					// La cuenta guardada ya no existe: crear una nueva
					__ORB.auth_token = "";
					__orb_token_save("");
					__orb_request("auth_guest", {}, method({ cb: cb }, function(_ok2, _d2) { __orb_auth_done(_ok2, _d2, cb); }));
					return;
				}
			}
			__orb_call(cb, false, _d);
		}));
		return;
	}
	__orb_request("auth_guest", {}, method({ cb: _callback }, function(_ok, _d) { __orb_auth_done(_ok, _d, cb); }));
}

/// Crea usuario y contraseña. Si ya era invitado, se queda con su progreso.
/// _callback(ok, datos_o_error)  errores: "user_taken", "bad_user" (3 a 24 letras, números, _ . -), "bad_pass" (6 o más)
function orb_register(_user, _pass, _callback = undefined) {
	__orb_init();
	__orb_request("auth_register", { user: string(_user), pass: string(_pass) }, method({ cb: _callback }, function(_ok, _d) { __orb_auth_done(_ok, _d, cb); }));
}

/// Entra con usuario y contraseña (por ejemplo desde otra PC).
/// _callback(ok, datos_o_error)  errores: "wrong_login", "banned"
function orb_login(_user, _pass, _callback = undefined) {
	__orb_init();
	__orb_request("auth_login", { user: string(_user), pass: string(_pass) }, method({ cb: _callback }, function(_ok, _d) { __orb_auth_done(_ok, _d, cb); }));
}

/// Sale de la cuenta y borra el token guardado en esta PC.
function orb_logout(_callback = undefined) {
	__orb_init();
	__orb_request("auth_logout", {}, _callback);
	__ORB.uid = "";
	__ORB.name = "";
	__ORB.auth_token = "";
	__orb_token_save("");
}

/// Cambia el nombre de tu cuenta (máximo 24 letras). Los de tu sala lo ven al momento.
function orb_set_name(_name, _callback = undefined) {
	__orb_init();
	__orb_request("set_name", { name: string(_name) }, method({ cb: _callback }, function(_ok, _d) {
		if (_ok && is_string(_d)) __ORB.name = _d;
		__orb_call(cb, _ok, _d);
	}));
}

function orb_me()           { __orb_init(); return __ORB.uid; }          // id de tu cuenta ("" si no tienes)
function orb_my_name()      { __orb_init(); return __ORB.name; }
function orb_is_logged_in() { __orb_init(); return __ORB.uid != ""; }

/// Id de cuenta de otro jugador de tu sala ("" si no tiene cuenta)
function orb_player_uid(_player) {
	__orb_init();
	if (_player == __ORB.my_id) return __ORB.uid;
	var _pl = __ORB.players[$ string(_player)];
	return is_struct(_pl) ? _pl.uid : "";
}

/// Nombre de cuenta de otro jugador de tu sala ("" si no tiene cuenta)
function orb_player_name(_player) {
	__orb_init();
	if (_player == __ORB.my_id) return __ORB.name;
	var _pl = __ORB.players[$ string(_player)];
	return is_struct(_pl) ? _pl.name : "";
}

// ---------------- Extras (depuración) ----------------

/// Dibuja el estado de la conexión (útil mientras desarrollas). Úsalo en un Draw GUI.
function orb_debug_draw(_x, _y) {
	__orb_init();
	var _col = (__ORB.status == "connected") ? c_lime : ((__ORB.status == "connecting") ? c_yellow : c_red);
	var _lines = [
		"ORBITA: " + __ORB.status + "  (" + (ORB_SECURE ? "wss://" : "ws://") + ORB_HOST + ":" + string(ORB_PORT) + ")",
		"Mi id: " + string(__ORB.my_id) + "   Ping: " + string(__ORB.ping) + " ms" + ((__ORB.uid != "") ? ("   Cuenta: " + __ORB.name) : ""),
		"Sala: " + ((__ORB.cur_room == "") ? "(ninguna)" : __ORB.cur_room) + "   Puesto: " + string(__ORB.slot) + (orb_is_host() ? "   [HOST]" : ""),
		"Jugadores: " + string(orb_player_count() + ((__ORB.cur_room == "") ? 0 : 1)) + (__ORB.in_queue ? ("   Buscando: " + string(__ORB.queue_count) + "/" + string(__ORB.queue_size)) : "")
	];
	draw_set_halign(fa_left);
	draw_set_valign(fa_top);
	for (var i = 0; i < array_length(_lines); i++) {
		draw_set_colour(c_black);
		draw_text(_x + 1, _y + i * 18 + 1, _lines[i]);
		draw_set_colour(i == 0 ? _col : c_white);
		draw_text(_x, _y + i * 18, _lines[i]);
	}
	draw_set_colour(c_white);
}
