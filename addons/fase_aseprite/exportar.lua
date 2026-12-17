-- Exporta a arte do Aseprite pro Godot: cada camada visível de um grupo vira
-- <saida>/<grupo>/<camada>.png, cortado no desenho, e o camadas.json diz onde cada uma fica.
-- Um grupo dentro do grupo vira um PNG só, com o nome dele (todas as camadas visíveis juntas).
-- Quem chama é o plugin (addons/fase_aseprite/plugin.gd), quando o .aseprite muda.
local spr = app.activeSprite
local saida = app.params.saida
local linhas = {}

-- desenha a camada (ou o grupo inteiro) numa imagem do tamanho da tela
local function desenhar(img, camada)
  if not camada.isVisible then return end
  if camada.isGroup then
    for _, filha in ipairs(camada.layers) do desenhar(img, filha) end
  elseif camada.isImage then
    local cel = camada:cel(1)
    if cel then img:drawImage(cel.image, cel.position, cel.opacity * camada.opacity // 255, camada.blendMode) end
  end
end

for _, grupo in ipairs(spr.layers) do
  if not grupo.isGroup then
    print("camada fora de grupo, fica só no Aseprite: " .. grupo.name)
  elseif grupo.isVisible then
    local pasta = app.fs.joinPath(saida, grupo.name)
    app.fs.makeAllDirectories(pasta)
    for _, l in ipairs(grupo.layers) do
      local tela = Image(spr.width, spr.height, spr.colorMode)
      desenhar(tela, l)
      local r = tela:shrinkBounds()
      -- camada escondida ou vazia não sai
      if r.width > 0 then
        local img = Image(r.width, r.height, spr.colorMode)
        img:drawImage(tela, Point(-r.x, -r.y))
        img:saveAs(app.fs.joinPath(pasta, l.name .. ".png"))
        linhas[#linhas+1] = string.format('{"grupo": "%s", "nome": "%s", "x": %d, "y": %d, "w": %d, "h": %d}',
          grupo.name, l.name, r.x, r.y, r.width, r.height)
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
