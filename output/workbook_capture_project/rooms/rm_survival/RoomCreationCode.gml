/// rm_survival (야생): the controller builds the map a little every step behind a loading
/// screen, then places the hero and the camera at the start forest camp in the map centre.
global.wild_loading = true;
instance_create_depth(0, 0, -15000, obj_wild_controller);
