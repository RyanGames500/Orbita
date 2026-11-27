/// @description Órbita: arranca la conexión
// Este objeto lo crea orb_connect() solo. No hace falta ponerlo en las salas.
if (instance_number(obj_orb) > 1) {
	orb_duplicate = true;
	instance_destroy();
	exit;
}
orb_duplicate = false;
__orb_manager_create();

orb_login_guest();   // crea la cuenta la primera vez; las siguientes vuelve sola a la misma

orb_on(ORB_EV_LOGIN, function(_d, _from) {
    show_debug_message("Entré como " + _d.name + " (" + _d.uid + ")");
    // Aquí cargas su progreso
    orb_db_get("mi_perfil", "", function(_ok, _p) {
        if (_ok) { oro = _p.oro; nivel = _p.nivel; }
    });
});