from pathlib import Path
p=Path('src/client/Enemies/Vetto/VettoMotion.luau')
s=p.read_text().replace('function Motion.Start()\n\tRunService','function Motion.Start()\n\tlocal scanElapsed = 1\n\tRunService')
s=s.replace('for _, model in Collection:GetDescendants() do\n\t\t\tif model:IsA("Model") and model:GetAttribute("VettoCombatManaged") == true and not actors[model] then\n\t\t\t\tregister(model)\n\t\t\tend\n\t\tend','scanElapsed += dt\n\t\tif scanElapsed >= 1 then\n\t\t\tscanElapsed = 0\n\t\t\tfor _, model in Collection:GetDescendants() do\n\t\t\t\tif model:IsA("Model") and model:GetAttribute("VettoCombatManaged") == true and not actors[model] then\n\t\t\t\t\tregister(model)\n\t\t\t\tend\n\t\t\tend\n\t\tend')
p.write_text(s)
