-- Exporta a fase desenhada no Aseprite pro Godot: cada camada visível de um grupo vira
-- <saida>/<grupo>/<camada>.png, cortado no desenho, e o camadas.json diz onde cada uma fica.
-- Quem chama é o plugin (addons/fase_aseprite/plugin.gd), quando o .aseprite muda.
local spr = app.activeSprite
local saida = app.params.saida
local linhas = {}

for _, grupo in ipairs(spr.layers) do
  if not grupo.isGroup then
    print("camada fora de grupo, não vai pro Godot: " .. grupo.name)
  elseif grupo.isVisible then
    local pasta = app.fs.joinPath(saida, grupo.name)
    app.fs.makeAllDirectories(pasta)
    for _, l in ipairs(grupo.layers) do
      local cel = l:cel(1)
      if l.isImage and l.isVisible and cel then
        local r = cel.image:shrinkBounds()
        local img = cel.image
        if r.width ~= img.width or r.height ~= img.height then
          img = Image(r.width, r.height, spr.colorMode)
          for px in cel.image:pixels(r) do img:putPixel(px.x - r.x, px.y - r.y, px()) end
        end
        img:saveAs(app.fs.joinPath(pasta, l.name .. ".png"))
        linhas[#linhas+1] = string.format('{"grupo": "%s", "nome": "%s", "x": %d, "y": %d, "w": %d, "h": %d}',
          grupo.name, l.name, cel.position.x + r.x, cel.position.y + r.y, r.width, r.height)
      end
    end
  end
end

local json = io.open(app.fs.joinPath(saida, "camadas.json"), "w")
json:write('{"md5": "' .. app.params.md5 .. '", "largura": ' .. spr.width .. ', "altura": ' .. spr.height .. ', "camadas": [\n')
json:write(table.concat(linhas, ",\n"))
json:write("\n]}\n")
json:close()
print(#linhas .. " camadas exportadas")
