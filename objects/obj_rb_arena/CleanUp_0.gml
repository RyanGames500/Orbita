/// @description Al salir del modo rollback: cerrar sesiones y dejar todo como estaba
terminar_partida();
orb_off("rb_go");
global.orb_state = {};
orb_spawn_views(true);
display_set_gui_size(gui_w_antes, gui_h_antes);
