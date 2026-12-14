import unreal as u
if '-ApexView' in u.SystemLibrary.get_command_line():
    import vista
    vista.boot()

