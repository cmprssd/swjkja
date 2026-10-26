#[test]
fn scratch_turns() {
    let gamedata = std::path::PathBuf::from("/mnt/d/SteamLibrary/steamapps/common/Jedi Academy/GameData");
    let vfs = swjkja_fs::Vfs::mount_game(&[gamedata], &["base"]).unwrap();
    for map in std::env::var("MAPS").unwrap().split(',') {
        let bsp = swjkja_bsp::Bsp::parse(&vfs.read(&format!("maps/{map}.bsp")).unwrap()).unwrap();
        let models = swjkja_render::models::StaticModels::load(&vfs, &bsp, &[], &format!("maps/{map}.bsp"), 0);
        for (n, m) in models.instances.iter().enumerate() {
            let Some(rig) = &m.rig else { continue };
            let t = &rig.timeline;
            let legs: Vec<_> = t.legs.iter().filter(|c| c.start < 60000).map(|c| (c.anim.as_str(), c.start)).collect();
            eprintln!("{map} {n} {:?} legs {:?} look {:?} yaw {:?}", m.origin, legs, t.look, t.yaw);
        }
    }
}
