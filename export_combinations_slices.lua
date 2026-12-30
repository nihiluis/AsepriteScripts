--[[

Description:
An Aseprite script to export all slices as .png files in groups.

Usage:
Slices are exported to .png files. The name of the files
are the name of the slices. To group different slices,
use the user data field of the slice as the group number.
You can create subgroups to save the files in nested folders
by using the path separator symbol of your operative system
(which is "/" for GNU/Linux and "\" for Windows). For example:
"group1\subgroup1\subsubgroup1" (Windows)
"group1/subgroup1/subsubgroup2" (Linux)
"group1\subgroup2"              (Windows)
"group1\subgroup2\subsubgroup2" (Windows)
"group1\subgroup2\subsubgroup2" (Windows)
If the user data field is empty, then no group is assigned
and the slice is exported to the root selected folder.

About:
Made by Gaspi. Commissioned by Imvested.
   - Web: https://gaspi.games/
   - Twitter: @_Gaspi

--]]

-- Import main.
local err = dofile("main.lua")
if err ~= 0 then return err end

local currently_visible_layers = {}

local function exportCombinations(sprite, g, output_path, data)
    if #g == 0 then
        -- os.execute("mkdir \"" .. Dirname(output_path) .. "\"")
        local combination_text = table.concat(currently_visible_layers, "-")
        local filename = output_path:gsub("{layerpair}", combination_text)

        if data.spritesheet then
            ExportIfChanged(filename, function(path)
                app.command.ExportSpriteSheet{
                    ui=false,
                    askOverwrite=false,
                    type=SpriteSheetType.HORIZONTAL,
                    columns=0,
                    rows=0,
                    width=0,
                    height=0,
                    bestFit=false,
                    textureFilename=path,
                    dataFilename="",
                    dataFormat=SpriteSheetDataFormat.JSON_HASH,
                    borderPadding=0,
                    shapePadding=0,
                    innerPadding=0,
                    trim=data.trim,
                    mergeDuplicates=data.mergeDuplicates,
                    extrude=false,
                    openGenerated=false,
                    layer="",
                    tag="",
                    splitLayers=false,
                    listLayers=layer,
                    listTags=true,
                    listSlices=true,
                }
            end)
        else
            ExportIfChanged(filename, function(path) sprite:saveCopyAs(path) end)
        end

        return
    end

    local groups = CopyTable(g)
    -- Ignore isolated layers
    while groups[1] ~= nil and not groups[1].isGroup do
        table.remove(groups, 1)
    end

    if groups[1] == nil then return end

    local changing_group = groups[1]
    table.remove(groups, 1)
    for _, layer in ipairs(changing_group.layers) do
        layer.isVisible = true
        local idx = table.insert(currently_visible_layers, layer.name)
        exportCombinations(sprite, groups, output_path, data)
        layer.isVisible = false
        table.remove(currently_visible_layers, idx)
    end
end

-- Open main dialog.
local dlg = Dialog("Export slices")
dlg:file {
    id = "directory",
    label = "Output directory:",
    filename = Sprite.filename,
    open = false
}
dlg:entry {
    id = "filename",
    label = "File name format:",
    text = "{spritename}_{layerpair}_{slicename}"
}
dlg:combobox {
    id = 'format',
    label = 'Export Format:',
    option = 'png',
    options = { 'png', 'gif', 'jpg' }
}
dlg:slider { id = 'scale', label = 'Export Scale:', min = 1, max = 10, value = 1 }
dlg:check{
    id = "spritesheet",
    label = "Export as spritesheet:",
    selected = false,
    onclick = function()
        -- Show this options only if spritesheet is checked.
        dlg:modify{
            id = "trim",
            visible = dlg.data.spritesheet
        }
        dlg:modify{
            id = "mergeDuplicates",
            visible = dlg.data.spritesheet
        }
    end
}
dlg:check{
    id = "trim",
    label = "  Trim:",
    selected = false,
    visible = false
}
dlg:check{
    id = "mergeDuplicates",
    label = "  Merge duplicates:",
    selected = false,
    visible = false
}
dlg:check { id = "save", label = "Save sprite:", selected = false }
dlg:button { id = "ok", text = "Export" }
dlg:button { id = "cancel", text = "Cancel" }
dlg:show()

if not dlg.data.ok then return 0 end

-- Get path and filename
local output_path = Dirname(dlg.data.directory)
local filename = dlg.data.filename .. "." .. dlg.data.format

if output_path == nil then
    local dlg = MsgDialog("Error", "No output directory was specified.")
    dlg:show()
    return 1
end

filename = filename:gsub("{spritename}",
    RemoveExtension(Basename(Sprite.filename)))

-- Save original bounds to restore later.
Sprite:resize(Sprite.width * dlg.data.scale, Sprite.height * dlg.data.scale)
local og_bounds = Sprite.bounds

-- Count how many times a slice with the same name and group exist.
local slice_count = {}
for _, slice in ipairs(Sprite.slices) do
    local slice_id = slice.data .. Sep .. slice.name
    if slice_count[slice_id] == nil then
        slice_count[slice_id] = 1
    else
        slice_count[slice_id] = slice_count[slice_id] + 1
    end
end

-- Export slices.
for _, slice in ipairs(Sprite.slices) do
    -- Keep track of the origin offset.
    og_bounds.x = og_bounds.x - slice.bounds.x
    og_bounds.y = og_bounds.y - slice.bounds.y

    -- Crop the sprite to this slice's size and position.
    Sprite:crop(slice.bounds)

    -- Save the cropped sprite.
    local slice_id = slice.data .. Sep .. slice.name
    local slice_filename = filename:gsub("{slicename}", slice.name)
    slice_filename = slice_filename:gsub("{spritename}",
                         RemoveExtension(Basename(Sprite.filename)))
    if slice_count[slice_id] > 1 then
        slice_filename = slice_filename .. "_" .. slice_count[slice_id]
    end

    -- Create output dir in case it doesn't exist.
    -- os.execute("mkdir \"" .. Dirname(output_path .. slice_filename) .. "\"")
    if not string.find(slice_filename, "{layerpair}") then
        local dlg = MsgDialog("Error", "{layerpair} must be in the format string.")
        dlg:show()
        return 1
    end
    slice_count[slice_id] = slice_count[slice_id] - 1
    -- Sprite:saveCopyAs(output_path .. slice_filename)
    local layers_visibility_data = HideLayers(Sprite)
    exportCombinations(Sprite, Sprite.layers, output_path .. slice_filename, dlg.data)

    RestoreLayersVisibility(Sprite, layers_visibility_data)
end

-- Restore original bounds.
Sprite:crop(og_bounds)
Sprite:resize(Sprite.width / dlg.data.scale, Sprite.height / dlg.data.scale)

-- Save the original file if specified
if dlg.data.save then Sprite:saveAs(dlg.data.directory) end

-- Success dialog.
local dlg = MsgDialog("Success!", "Exported " .. #Sprite.slices .. " slices.")
dlg:show()

return 0
