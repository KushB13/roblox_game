"""Runs when the editor opens the project. Imports the art once, and again whenever Art/Export changes."""
import unreal

import starwright_setup


def _when_settled(_dt):
    if unreal.AssetRegistryHelpers.get_asset_registry().is_loading_assets():
        return
    unreal.unregister_slate_post_tick_callback(_handle)
    if starwright_setup.is_stale():
        starwright_setup.run()


# BuildAndTest.ps1 calls starwright_setup itself, so stay out of its way.
if "executepythonscript" not in unreal.SystemLibrary.get_command_line().lower():
    _handle = unreal.register_slate_post_tick_callback(_when_settled)
