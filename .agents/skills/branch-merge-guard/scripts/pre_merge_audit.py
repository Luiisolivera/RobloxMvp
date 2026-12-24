#!/usr/bin/env python3
"""Auditoría pre-merge y post-merge para SalvandoDimensiones.

Verifica:
1. Estado de Git, archivos binarios prohibidos y simulación de merge sin tocar el árbol de trabajo
   (`git merge-tree --write-tree`).
2. Cruces de propiedad por Rol (Roles 1-4 de GEMINI.md).
3. Integridad de código Luau en `src/`: marcadores de conflicto, `--!strict`, ubicación válida de
   archivos, balance sintáctico de bloques/delimitadores, `require`/`WaitForChild` rotos e IDs duplicados.
4. Consistencia de héroes (CharacterDef + Kit + Skin Default + VFX).
5. Paridad y validez de `default.project.json`, archivos `.rbxmx` en `art/` y ejecución de `build_rbxlx.py`.
"""

from __future__ import annotations

import argparse
import json
import re
import subprocess
import sys
import xml.etree.ElementTree as ET
from dataclasses import asdict, dataclass
from pathlib import Path
from typing import Iterable

def _resolve_repo_root() -> Path:
    here = Path(__file__).resolve()
    for parent in here.parents:
        if (parent / "default.project.json").is_file() or (parent / ".git").exists():
            return parent
    return here.parents[4]


ROOT = _resolve_repo_root()

FORBIDDEN_EXTS_IN_REPO = {
    ".blend",
    ".fbx",
    ".glb",
    ".gltf",
    ".mp4",
    ".rbxm",
    ".rbxl",
    ".rbxlx",
    ".exe",
    ".dll",
    ".zip",
    ".7z",
    ".rar",
    ".rgba",
    ".gif",
}
ALLOWED_ART_EXTS = {".rbxmx", ".json", ".png", ".jpg", ".jpeg", ".md"}
MAX_FILE_SIZE_BYTES = 25 * 1024 * 1024  # 25 MB

ALLOWED_ROOT_SHARED = {
    "Config.luau",
    "MovementConfig.luau",
    "AbilityMath.luau",
    "Types.luau",
    "AssetRegistry.luau",
}
ALLOWED_ROOT_SERVER = {
    "GameServer.server.luau",
    "MapBuilder.luau",
    "EnemyService.luau",
}
ALLOWED_ROOT_CLIENT = {
    "ClientController.client.luau",
}

ROLE_OWNERSHIP: list[tuple[str, tuple[str, ...]]] = [
    (
        "Rol 1 (Core, Red, Salas y Meta-Progresión)",
        (
            "src/server/GameServer.server.luau",
            "src/server/Services/PartyService.luau",
            "src/server/Services/ProgressionService.luau",
            "src/shared/Types.luau",
        ),
    ),
    (
        "Rol 2 (Combate, Héroes e Ítems Anime)",
        (
            "src/server/Services/CombatService.luau",
            "src/server/Services/Combat/",
            "src/shared/Definitions/Characters/",
            "src/shared/Definitions/Items.luau",
            "src/shared/Definitions/Augments.luau",
            "src/client/Controllers/InputController.luau",
        ),
    ),
    (
        "Rol 3 (Mundos Procedurales, IA y Jefes)",
        (
            "src/server/MapBuilder.luau",
            "src/server/Maps/",
            "src/server/EnemyService.luau",
            "src/server/Enemies/",
            "src/server/Services/MissionService.luau",
            "src/server/Services/ShopNpcService.luau",
            "src/shared/Configs/",
            "src/shared/Definitions/Universes.luau",
            "src/shared/Definitions/Enemies/",
            "src/shared/AssetRegistry.luau",
        ),
    ),
    (
        "Rol 4 (UI, Cámara, VFX, Animación y Audio)",
        (
            "src/client/ClientController.client.luau",
            "src/client/Controllers/UIController.luau",
            "src/client/Controllers/VFXController.luau",
            "src/client/Controllers/VFX/",
            "src/client/Controllers/Animations/",
            "src/client/Controllers/HeroAnimationController.luau",
            "src/client/Controllers/GalleryInspection.luau",
            "src/client/Controllers/CameraController.luau",
        ),
    ),
]


@dataclass
class Finding:
    category: str  # AUTO_FIX | BLOCKER | WARNING
    code: str
    message: str
    file: str | None = None
    hint: str | None = None


def run_git(args: list[str]) -> subprocess.CompletedProcess[str]:
    return subprocess.run(
        ["git", *args],
        cwd=ROOT,
        text=True,
        encoding="utf-8",
        errors="replace",
        capture_output=True,
        check=False,
    )


def classify_role(rel_path: str) -> str | None:
    norm = rel_path.replace("\\", "/")
    for role_name, prefixes in ROLE_OWNERSHIP:
        for prefix in prefixes:
            if norm == prefix or (prefix.endswith("/") and norm.startswith(prefix)):
                return role_name
    return None


def check_git_workspace(findings: list[Finding], require_clean: bool) -> dict[str, object]:
    status_proc = run_git(["status", "--porcelain=v1", "-uall"])
    branch_proc = run_git(["rev-parse", "--abbrev-ref", "HEAD"])
    current_branch = branch_proc.stdout.strip() if branch_proc.returncode == 0 else "UNKNOWN"

    modified: list[str] = []
    untracked: list[str] = []
    for raw_line in status_proc.stdout.splitlines():
        if len(raw_line) < 4:
            continue
        xy = raw_line[:2]
        path_part = raw_line[3:].strip().strip('"')
        if " -> " in path_part:
            path_part = path_part.split(" -> ", 1)[1].strip('"')
        if xy == "??":
            untracked.append(path_part)
        else:
            modified.append(path_part)

    if require_clean and (modified or untracked):
        findings.append(
            Finding(
                category="BLOCKER",
                code="GIT_DIRTY_TREE",
                message=(
                    f"El árbol de trabajo en `{current_branch}` tiene {len(modified)} archivo(s) "
                    f"modificado(s) y {len(untracked)} sin seguimiento."
                ),
                hint="Haz commit, stash o limpia los archivos pendientes antes de ejecutar `git merge`.",
            )
        )

    # Revisar archivos rastreados + sin seguimiento dentro de art/ y src/ por binarios prohibidos
    tracked_proc = run_git(["ls-files"])
    tracked_files = [line.strip() for line in tracked_proc.stdout.splitlines() if line.strip()]
    candidates = sorted(set(tracked_files) | set(untracked) | set(modified))

    for rel in candidates:
        norm = rel.replace("\\", "/")
        if norm in {"SalvandoDimensiones_Offline.rbxlx", "RiftDemo.rbxlx"}:
            continue
        if norm.startswith("tools/roblox-vfx-editor/"):
            continue
        full = ROOT / norm
        if not full.is_file():
            continue
        if full.name == ".gitkeep":
            continue
        ext = full.suffix.lower()

        if norm.startswith("art/") and ext not in ALLOWED_ART_EXTS:
            findings.append(
                Finding(
                    category="BLOCKER",
                    code="FORBIDDEN_ART_BINARY",
                    message=f"Archivo con extensión no permitida en `art/`: `{norm}` (`{ext or 'sin extensión'}`).",
                    file=norm,
                    hint="En `art/` solo se versionan `.rbxmx`, `.json`, `.png`, `.jpg` y `.md`. Mueve/elimina el binario o agrégalo a `.gitignore`.",
                )
            )
        elif ext in FORBIDDEN_EXTS_IN_REPO and not norm.startswith("archive/"):
            findings.append(
                Finding(
                    category="BLOCKER",
                    code="FORBIDDEN_REPO_BINARY",
                    message=f"Binario pesado o ejecutable detectado en el repositorio: `{norm}`.",
                    file=norm,
                    hint="No debe subirse a Git. Confirma con el usuario si debe ignorarse o moverse fuera del repo.",
                )
            )

        size = full.stat().st_size
        if size > MAX_FILE_SIZE_BYTES:
            mb = size / (1024 * 1024)
            findings.append(
                Finding(
                    category="BLOCKER",
                    code="OVERSIZED_FILE",
                    message=f"Archivo mayor a 25 MB detectado (`{mb:.1f} MB`): `{norm}`.",
                    file=norm,
                    hint="Verifica si es un binario crudo que no debe versionarse en Git.",
                )
            )

    return {
        "current_branch": current_branch,
        "modified_count": len(modified),
        "untracked_count": len(untracked),
    }


def resolve_git_ref(ref: str) -> str | None:
    for candidate in (ref, f"origin/{ref}"):
        proc = run_git(["rev-parse", "--verify", f"{candidate}^{{commit}}"])
        if proc.returncode == 0:
            return candidate
    return None


def simulate_branch_merge(source: str, target: str, findings: list[Finding]) -> dict[str, object]:
    src_ref = resolve_git_ref(source)
    tgt_ref = resolve_git_ref(target)
    if not src_ref or not tgt_ref:
        missing = source if not src_ref else target
        findings.append(
            Finding(
                category="BLOCKER",
                code="BRANCH_NOT_FOUND",
                message=f"No se encontró la referencia de rama `{missing}` en local ni en `origin/`.",
                hint="Ejecuta `git fetch origin --prune` y verifica el nombre exacto (`Alejandro`, `Aguero`, `Acevedo`, `Jhuver`, `main`).",
            )
        )
        return {"resolved": False}

    ahead_proc = run_git(["rev-list", "--left-right", "--count", f"{tgt_ref}...{src_ref}"])
    target_only, source_only = 0, 0
    if ahead_proc.returncode == 0:
        parts = ahead_proc.stdout.strip().split()
        if len(parts) == 2:
            target_only, source_only = int(parts[0]), int(parts[1])

    base_proc = run_git(["merge-base", tgt_ref, src_ref])
    merge_base = base_proc.stdout.strip() if base_proc.returncode == 0 else ""

    src_changed: set[str] = set()
    tgt_changed: set[str] = set()
    if merge_base:
        s_diff = run_git(["diff", "--name-only", f"{merge_base}..{src_ref}"])
        t_diff = run_git(["diff", "--name-only", f"{merge_base}..{tgt_ref}"])
        src_changed = {l.strip() for l in s_diff.stdout.splitlines() if l.strip()}
        tgt_changed = {l.strip() for l in t_diff.stdout.splitlines() if l.strip()}

    overlapping_files = sorted(src_changed & tgt_changed)

    # Detectar roles tocados por la rama origen
    roles_touched: dict[str, list[str]] = {}
    for f in sorted(src_changed):
        role = classify_role(f)
        if role:
            roles_touched.setdefault(role, []).append(f)

    if len(roles_touched) > 1:
        summary = "; ".join(f"{r}: {len(files)} archivo(s)" for r, files in roles_touched.items())
        findings.append(
            Finding(
                category="WARNING",
                code="CROSS_ROLE_CHANGES",
                message=f"La rama `{src_ref}` modifica archivos de múltiples roles ({summary}).",
                hint="Revisa que los cambios cruzados respeten los contratos de `src/shared/Types.luau` y no pisen lógica de otro integrante.",
            )
        )

    # Simulación real sin tocar el working tree con git merge-tree --write-tree
    mt_proc = run_git(["merge-tree", "--write-tree", "--messages", tgt_ref, src_ref])
    conflict_files: list[str] = []
    conflict_details: list[str] = []
    if mt_proc.returncode != 0:
        for line in mt_proc.stdout.splitlines():
            if line.startswith("CONFLICT "):
                conflict_details.append(line.strip())
                m = re.search(r"Merge conflict in (.+)$", line.strip())
                if m:
                    conflict_files.append(m.group(1))
                else:
                    conflict_files.append(line.strip())

        for cfile in sorted(set(conflict_files)):
            is_additive_hotspot = cfile in {
                "default.project.json",
                "build_rbxlx.py",
                "src/client/Controllers/VFXController.luau",
            }
            findings.append(
                Finding(
                    category="AUTO_FIX" if is_additive_hotspot else "BLOCKER",
                    code="MERGE_CONFLICT_PREDICTED",
                    message=f"Conflicto de merge detectado entre `{src_ref}` y `{tgt_ref}` en `{cfile}`.",
                    file=cfile,
                    hint=(
                        "Conflicto en registro aditivo; puede resolverse combinando ambas entradas y re-ejecutando `build_rbxlx.py`."
                        if is_additive_hotspot
                        else "Conflicto de lógica o asset; revisa ambos bloques y consulta al usuario si hay ambigüedad semántica."
                    ),
                )
            )

    return {
        "resolved": True,
        "source_ref": src_ref,
        "target_ref": tgt_ref,
        "merge_base": merge_base[:10] if merge_base else None,
        "commits_to_merge": source_only,
        "target_ahead_commits": target_only,
        "source_changed_files": len(src_changed),
        "overlapping_files": overlapping_files,
        "predicted_conflicts": conflict_details,
        "roles_touched": {k: len(v) for k, v in roles_touched.items()},
    }


def strip_luau_comments_and_strings(source: str) -> tuple[str, str | None]:
    """Reemplaza comentarios y literales de cadena por espacios conservando saltos de línea.

    Retorna `(codigo_limpio, error_lexico_opcional)`.
    """
    out: list[str] = []
    i = 0
    n = len(source)

    def match_long_bracket(pos: int) -> int | None:
        if pos >= n or source[pos] != "[":
            return None
        j = pos + 1
        while j < n and source[j] == "=":
            j += 1
        if j < n and source[j] == "[":
            return j - pos - 1
        return None

    while i < n:
        ch = source[i]
        # Comentarios
        if ch == "-" and i + 1 < n and source[i + 1] == "-":
            lb = match_long_bracket(i + 2)
            if lb is not None:
                close_pat = "]" + ("=" * lb) + "]"
                end_idx = source.find(close_pat, i + 4 + lb)
                if end_idx == -1:
                    return "", "Comentario multilínea `--[[` sin cerrar."
                segment = source[i : end_idx + len(close_pat)]
                out.append("".join("\n" if c == "\n" else " " for c in segment))
                i = end_idx + len(close_pat)
                continue
            end_idx = source.find("\n", i + 2)
            if end_idx == -1:
                out.append(" " * (n - i))
                break
            out.append(" " * (end_idx - i))
            i = end_idx
            continue

        # Long string [[ ... ]] o [=[ ... ]=]
        lb = match_long_bracket(i)
        if lb is not None:
            close_pat = "]" + ("=" * lb) + "]"
            end_idx = source.find(close_pat, i + 2 + lb)
            if end_idx == -1:
                return "", "Cadena multilínea `[[` sin cerrar."
            segment = source[i : end_idx + len(close_pat)]
            out.append('""' + "".join("\n" if c == "\n" else " " for c in segment[2:]))
            i = end_idx + len(close_pat)
            continue

        # Strings simples, dobles o interpoladas (`...`)
        if ch in ('"', "'", "`"):
            quote = ch
            out.append('"' if quote != "`" else "`")
            i += 1
            brace_depth = 0
            closed = False
            while i < n:
                c = source[i]
                if c == "\\" and i + 1 < n:
                    out.append("  ")
                    i += 2
                    continue
                if quote == "`" and c == "{":
                    brace_depth += 1
                    out.append(" ")
                    i += 1
                    continue
                if quote == "`" and c == "}" and brace_depth > 0:
                    brace_depth -= 1
                    out.append(" ")
                    i += 1
                    continue
                if c == quote and brace_depth == 0:
                    out.append('"' if quote != "`" else "`")
                    i += 1
                    closed = True
                    break
                if c == "\n" and quote in ('"', "'"):
                    return "", f"Cadena con `{quote}` sin cerrar antes de fin de línea."
                out.append("\n" if c == "\n" else " ")
                i += 1
            if not closed:
                return "", f"Cadena con `{quote}` sin cerrar al final del archivo."
            continue

        out.append(ch)
        i += 1

    return "".join(out), None


def check_luau_syntax_balance(rel_path: str, source: str, findings: list[Finding]) -> None:
    cleaned, lex_err = strip_luau_comments_and_strings(source)
    if lex_err:
        findings.append(
            Finding(
                category="BLOCKER",
                code="LUAU_LEXICAL_ERROR",
                message=f"Error léxico en `{rel_path}`: {lex_err}",
                file=rel_path,
            )
        )
        return

    # Verificar paréntesis, llaves y corchetes balanceados
    pairs = {"(": ")", "{": "}", "[": "]"}
    closing = {")": "(", "}": "{", "]": "["}
    stack: list[tuple[str, int]] = []
    line_no = 1
    for ch in cleaned:
        if ch == "\n":
            line_no += 1
            continue
        if ch in pairs:
            stack.append((ch, line_no))
        elif ch in closing:
            if not stack or stack[-1][0] != closing[ch]:
                findings.append(
                    Finding(
                        category="BLOCKER",
                        code="LUAU_UNBALANCED_DELIM",
                        message=f"Delimitador `{ch}` inesperado cerca de la línea {line_no} en `{rel_path}`.",
                        file=rel_path,
                    )
                )
                return
            stack.pop()
    if stack:
        open_ch, open_line = stack[-1]
        findings.append(
            Finding(
                category="BLOCKER",
                code="LUAU_UNCLOSED_DELIM",
                message=f"Delimitador `{open_ch}` abierto en línea {open_line} sin cerrar en `{rel_path}`.",
                file=rel_path,
            )
        )
        return

    # Verificar balance de bloques Luau:
    # `function`, `if/elseif` -> `then` (ojo: `if` expresión inline en Luau NO lleva `end`, solo statements `if`),
    # `do` (cubre `do..end`, `while..do..end`, `for..do..end`), `repeat..until`.
    # En Luau, `if cond then a else b` como expresión ocurre tras `=`, `return`, `(`, `,`, `{`, `[`, `and`, `or`, `not`, `..`, operadores.
    TOKEN_RE = re.compile(
        r"0[xX][0-9a-fA-F_]+|0[bB][01_]+|\d+(?:\.\d+)?(?:[eE][+-]?\d+)?"
        r"|[A-Za-z_][A-Za-z0-9_]*"
        r"|==|~=|<=|>=|\.\.=|\.\.|\+=|-=|\*=|/=|//=|%=|\^=|//|::|->"
        r'|[=(),{}\[\]+\-*/%^#<>~.:;?\"`]'
    )
    EXPR_PREDECESSORS = {
        "=",
        "(",
        ",",
        "{",
        "[",
        "+",
        "-",
        "*",
        "/",
        "//",
        "%",
        "^",
        "..",
        "==",
        "~=",
        "<=",
        ">=",
        "<",
        ">",
        "+=",
        "-=",
        "*=",
        "/=",
        "//=",
        "%=",
        "^=",
        "..=",
        "return",
        "and",
        "or",
        "not",
    }

    tokens: list[tuple[str, int]] = []
    for m in TOKEN_RE.finditer(cleaned):
        tok = m.group(0)
        ln = cleaned.count("\n", 0, m.start()) + 1
        tokens.append((tok, ln))

    block_stack: list[tuple[str, int]] = []
    last_else_was_expr = False
    for idx, (tok, ln) in enumerate(tokens):
        prev_tok = tokens[idx - 1][0] if idx > 0 else ""

        # Ignorar nombres de campos/métodos tras `.` o `:`
        if prev_tok in {".", ":"}:
            last_else_was_expr = False
            continue

        if tok == "function":
            block_stack.append(("function", ln))
            last_else_was_expr = False
        elif tok == "if":
            top_is_expr_if = bool(block_stack and block_stack[-1][0] == "expr_if")
            is_expr_if = (
                prev_tok in EXPR_PREDECESSORS
                or (prev_tok == "then" and top_is_expr_if)
                or (prev_tok == "else" and last_else_was_expr)
            )
            block_stack.append(("expr_if" if is_expr_if else "stmt_if", ln))
            last_else_was_expr = False
        elif tok == "else":
            if block_stack and block_stack[-1][0] == "expr_if":
                block_stack.pop()
                last_else_was_expr = True
            else:
                last_else_was_expr = False
        elif tok == "do":
            block_stack.append(("do", ln))
            last_else_was_expr = False
        elif tok == "repeat":
            block_stack.append(("repeat", ln))
            last_else_was_expr = False
        elif tok == "end":
            last_else_was_expr = False
            if not block_stack or block_stack[-1][0] in {"repeat", "expr_if"}:
                findings.append(
                    Finding(
                        category="BLOCKER",
                        code="LUAU_UNEXPECTED_END",
                        message=f"`end` sobrante o mal cerrado en línea {ln} de `{rel_path}`.",
                        file=rel_path,
                    )
                )
                return
            block_stack.pop()
        elif tok == "until":
            last_else_was_expr = False
            if not block_stack or block_stack[-1][0] != "repeat":
                findings.append(
                    Finding(
                        category="BLOCKER",
                        code="LUAU_UNEXPECTED_UNTIL",
                        message=f"`until` sin `repeat` correspondiente en línea {ln} de `{rel_path}`.",
                        file=rel_path,
                    )
                )
                return
            block_stack.pop()
        else:
            last_else_was_expr = False

    if block_stack:
        btype, bline = block_stack[-1]
        findings.append(
            Finding(
                category="BLOCKER",
                code="LUAU_UNCLOSED_BLOCK",
                message=f"Bloque `{btype}` abierto cerca de la línea {bline} sin cerrar en `{rel_path}`.",
                file=rel_path,
            )
        )


def check_conflict_markers(paths: Iterable[Path], findings: list[Finding]) -> None:
    marker_re = re.compile(r"^(<{7}\s|={7}$|>{7}\s)", re.MULTILINE)
    for p in paths:
        if not p.is_file():
            continue
        try:
            text = p.read_text(encoding="utf-8", errors="replace")
        except OSError:
            continue
        m = marker_re.search(text)
        if m:
            ln = text.count("\n", 0, m.start()) + 1
            rel = p.relative_to(ROOT).as_posix()
            findings.append(
                Finding(
                    category="BLOCKER",
                    code="GIT_CONFLICT_MARKER",
                    message=f"Marcador de conflicto Git sin resolver en `{rel}:{ln}`.",
                    file=rel,
                    hint="Resuelve el conflicto antes de continuar con el build o el commit.",
                )
            )


def module_exists_in_dir(base_dir: Path, child_name: str) -> bool:
    candidates = [
        base_dir / f"{child_name}.luau",
        base_dir / f"{child_name}.lua",
        base_dir / f"{child_name}.server.luau",
        base_dir / f"{child_name}.client.luau",
        base_dir / child_name,
    ]
    return any(c.exists() for c in candidates)


def check_src_luau(findings: list[Finding], fix_strict: bool) -> dict[str, int]:
    src_root = ROOT / "src"
    luau_files = sorted(src_root.rglob("*.luau"))

    check_conflict_markers(
        [*luau_files, ROOT / "default.project.json", ROOT / "build_rbxlx.py"],
        findings,
    )

    # Regla 3.1: No dejar scripts sueltos en raíces de src/shared, src/server, src/client
    for root_dir, allowed in (
        (src_root / "shared", ALLOWED_ROOT_SHARED),
        (src_root / "server", ALLOWED_ROOT_SERVER),
        (src_root / "client", ALLOWED_ROOT_CLIENT),
    ):
        if not root_dir.is_dir():
            continue
        for entry in sorted(root_dir.iterdir()):
            if entry.is_file() and entry.name not in allowed:
                rel = entry.relative_to(ROOT).as_posix()
                findings.append(
                    Finding(
                        category="BLOCKER",
                        code="MISPLACED_ROOT_SCRIPT",
                        message=f"Script suelto fuera de su carpeta de dominio (`GEMINI.md` §3.1): `{rel}`.",
                        file=rel,
                        hint="Ubícalo en `Configs/`, `Definitions/`, `Services/`, `Enemies/`, `Maps/` o `Controllers/` según corresponda.",
                    )
                )

    strict_fixed = 0
    alias_dirs_template: dict[str, Path] = {
        "Shared": src_root / "shared",
        "HeroVFX": src_root / "client" / "Controllers" / "VFX" / "Heroes",
        "EnemyVFX": src_root / "client" / "Controllers" / "VFX" / "Enemies",
        "VFXFolder": src_root / "client" / "Controllers" / "VFX",
        "EnemiesFolder": src_root / "server" / "Enemies",
    }

    for fpath in luau_files:
        rel = fpath.relative_to(ROOT).as_posix()
        text = fpath.read_text(encoding="utf-8", errors="replace")
        stripped_leading = text.lstrip("\ufeff")
        first_line = stripped_leading.splitlines()[0].strip() if stripped_leading.splitlines() else ""

        if first_line != "--!strict":
            if fix_strict:
                new_text = "--!strict\n" + stripped_leading
                fpath.write_text(new_text, encoding="utf-8")
                text = new_text
                strict_fixed += 1
            else:
                findings.append(
                    Finding(
                        category="AUTO_FIX",
                        code="MISSING_STRICT_HEADER",
                        message=f"`{rel}` no comienza con `--!strict` en la primera línea.",
                        file=rel,
                        hint="Agrega `--!strict` en la línea 1 (o ejecuta este script con `--fix-strict`).",
                    )
                )

        check_luau_syntax_balance(rel, text, findings)

        # Verificar WaitForChild / require estáticos comunes para cazar módulos renombrados o faltantes
        local_aliases = dict(alias_dirs_template)
        is_init = fpath.name in {"init.luau", "init.lua", "init.server.luau", "init.client.luau"}
        script_dir = fpath.parent
        parent_dir = fpath.parent.parent if is_init else fpath.parent

        # Detectar aliases encadenados: `local Foo = script.Parent:WaitForChild("A"):WaitForChild("B")`
        for m in re.finditer(
            r'local\s+([A-Za-z_][A-Za-z0-9_]*)\s*=\s*([A-Za-z_][A-Za-z0-9_.]*)((?::WaitForChild\("[^"]+"\))+)',
            text,
        ):
            var_name, base_expr, chain_expr = m.group(1), m.group(2), m.group(3)
            children = re.findall(r':WaitForChild\("([^"]+)"\)', chain_expr)
            cur_dir: Path | None = None
            if base_expr in local_aliases:
                cur_dir = local_aliases[base_expr]
            elif base_expr == "script":
                cur_dir = script_dir if is_init else None
            elif base_expr == "script.Parent":
                cur_dir = parent_dir

            for child in children:
                if not cur_dir or not cur_dir.is_dir():
                    cur_dir = None
                    break
                if not module_exists_in_dir(cur_dir, child):
                    findings.append(
                        Finding(
                            category="BLOCKER",
                            code="MISSING_REQUIRED_MODULE",
                            message=f"`{rel}` referencia `:WaitForChild(\"{child}\")`, pero no existe en `{cur_dir.relative_to(ROOT).as_posix()}`.",
                            file=rel,
                            hint="Verifica si el módulo falta en esta rama o cambió de nombre.",
                        )
                    )
                    cur_dir = None
                    break
                cur_dir = (cur_dir / child) if (cur_dir / child).is_dir() else None

            if cur_dir and cur_dir.is_dir():
                local_aliases[var_name] = cur_dir

        # Verificar `require(Alias:WaitForChild("Mod"))` y `require(Shared.Configs.Mod)`
        for m in re.finditer(
            r'require\(\s*([A-Za-z_][A-Za-z0-9_]*):WaitForChild\("([^"]+)"\)(?::WaitForChild\("([^"]+)"\))?\s*\)',
            text,
        ):
            base_var, child1, child2 = m.group(1), m.group(2), m.group(3)
            base_dir = local_aliases.get(base_var)
            if base_dir and base_dir.is_dir():
                if not module_exists_in_dir(base_dir, child1):
                    findings.append(
                        Finding(
                            category="BLOCKER",
                            code="MISSING_REQUIRED_MODULE",
                            message=f"`{rel}` hace `require` de `{child1}` en `{base_dir.relative_to(ROOT).as_posix()}`, pero no existe.",
                            file=rel,
                        )
                    )
                elif child2 and (base_dir / child1).is_dir() and not module_exists_in_dir(base_dir / child1, child2):
                    findings.append(
                        Finding(
                            category="BLOCKER",
                            code="MISSING_REQUIRED_MODULE",
                            message=f"`{rel}` hace `require` de `{child1}/{child2}` en `{base_dir.relative_to(ROOT).as_posix()}`, pero no existe.",
                            file=rel,
                        )
                    )

        for m in re.finditer(r"require\(\s*Shared\.([A-Za-z0-9_]+)\.([A-Za-z0-9_]+)\s*\)", text):
            sub1, sub2 = m.group(1), m.group(2)
            target_dir = src_root / "shared" / sub1
            if target_dir.is_dir() and not module_exists_in_dir(target_dir, sub2):
                findings.append(
                    Finding(
                        category="BLOCKER",
                        code="MISSING_REQUIRED_MODULE",
                        message=f"`{rel}` hace `require(Shared.{sub1}.{sub2})`, pero no existe en `{target_dir.relative_to(ROOT).as_posix()}`.",
                        file=rel,
                    )
                )

    # Verificar IDs duplicados y completitud de héroes
    check_catalog_consistency(src_root, findings)

    return {"luau_files_checked": len(luau_files), "strict_headers_fixed": strict_fixed}


def check_catalog_consistency(src_root: Path, findings: list[Finding]) -> None:
    literal_id_pattern = re.compile(r'\bId\s*=\s*"([^"]+)"')
    any_id_pattern = re.compile(r"\bId\s*=\s*[^\s,}]+")

    for catalog_name, folder in (
        ("Characters", src_root / "shared" / "Definitions" / "Characters"),
        ("Enemies", src_root / "shared" / "Definitions" / "Enemies"),
    ):
        if not folder.is_dir():
            continue
        seen_ids: dict[str, str] = {}
        for mod in sorted(folder.rglob("*.luau")):
            if mod.name.startswith("_") or mod.name == "init.luau":
                continue
            rel = mod.relative_to(ROOT).as_posix()
            content = mod.read_text(encoding="utf-8", errors="replace")
            m = literal_id_pattern.search(content)
            if not m:
                if not any_id_pattern.search(content):
                    findings.append(
                        Finding(
                            category="WARNING",
                            code="DEFINITION_WITHOUT_ID",
                            message=f"El módulo de catálogo `{rel}` no declara un campo `Id = ...`.",
                            file=rel,
                        )
                    )
                continue
            def_id = m.group(1)
            if def_id in seen_ids:
                findings.append(
                    Finding(
                        category="BLOCKER",
                        code="DUPLICATE_CATALOG_ID",
                        message=f"`Id = \"{def_id}\"` duplicado en `{catalog_name}` entre `{seen_ids[def_id]}` y `{rel}`.",
                        file=rel,
                        hint="Cada definición debe tener un `Id` único; de lo contrario `init.luau` sobrescribe una con otra silenciosamente.",
                    )
                )
            else:
                seen_ids[def_id] = rel

            if catalog_name == "Characters":
                kit_path = src_root / "server" / "Services" / "Combat" / "Kits" / f"{def_id}.luau"
                skin_path = src_root / "shared" / "Definitions" / "Skins" / def_id / "Default.luau"
                vfx_path = src_root / "client" / "Controllers" / "VFX" / "Heroes" / f"{def_id}.luau"
                missing_parts: list[str] = []
                if not kit_path.is_file():
                    missing_parts.append(f"Kit (`{kit_path.relative_to(ROOT).as_posix()}`)")
                if not skin_path.is_file():
                    missing_parts.append(f"Skin Default (`{skin_path.relative_to(ROOT).as_posix()}`)")
                if not vfx_path.is_file():
                    missing_parts.append(f"VFX (`{vfx_path.relative_to(ROOT).as_posix()}`)")
                if missing_parts:
                    findings.append(
                        Finding(
                            category="WARNING",
                            code="INCOMPLETE_HERO_MODULES",
                            message=f"El héroe `{def_id}` (`{rel}`) no tiene todos los módulos estándar de `GEMINI.md` §3.1: falta {', '.join(missing_parts)}.",
                            file=rel,
                        )
                    )


def collect_rojo_paths(node: object, prefix: str = "DataModel") -> list[tuple[str, str]]:
    found: list[tuple[str, str]] = []
    if isinstance(node, dict):
        if "$path" in node and isinstance(node["$path"], str):
            found.append((prefix, node["$path"]))
        for k, v in node.items():
            if not k.startswith("$"):
                found.extend(collect_rojo_paths(v, f"{prefix}.{k}"))
    return found


def check_rojo_and_build(findings: list[Finding], run_offline_build: bool) -> dict[str, object]:
    proj_path = ROOT / "default.project.json"
    build_py = ROOT / "build_rbxlx.py"
    rojo_paths: list[tuple[str, str]] = []

    if not proj_path.is_file():
        findings.append(
            Finding(
                category="BLOCKER",
                code="MISSING_ROJO_PROJECT",
                message="No existe `default.project.json` en la raíz del repositorio.",
                file="default.project.json",
            )
        )
    else:
        try:
            proj_data = json.loads(proj_path.read_text(encoding="utf-8"))
            rojo_paths = collect_rojo_paths(proj_data.get("tree", {}))
        except json.JSONDecodeError as exc:
            findings.append(
                Finding(
                    category="BLOCKER",
                    code="INVALID_ROJO_JSON",
                    message=f"`default.project.json` tiene JSON inválido: {exc}",
                    file="default.project.json",
                )
            )

    for tree_key, rel_target in rojo_paths:
        norm = rel_target.replace("\\", "/")
        if norm == "tools" or norm.startswith("tools/"):
            findings.append(
                Finding(
                    category="BLOCKER",
                    code="TOOLS_MOUNTED_IN_ROJO",
                    message=f"`default.project.json` monta una ruta prohibida de `tools/`: `{norm}` en `{tree_key}`.",
                    file="default.project.json",
                    hint="`GEMINI.md` y `AGENTS.md` prohíben montar scripts de `tools/` en producción.",
                )
            )
        if not (ROOT / norm).exists():
            findings.append(
                Finding(
                    category="BLOCKER",
                    code="MISSING_ROJO_PATH",
                    message=f"La ruta `$path` `{norm}` declarada en `default.project.json` (`{tree_key}`) no existe en disco.",
                    file="default.project.json",
                )
            )

    if build_py.is_file():
        build_src = build_py.read_text(encoding="utf-8", errors="replace")
        if re.search(r'ROOT\s*/\s*"tools"', build_src) or "tools/" in build_src:
            findings.append(
                Finding(
                    category="BLOCKER",
                    code="TOOLS_MOUNTED_IN_BUILD_PY",
                    message="`build_rbxlx.py` referencia `tools/`, lo cual está prohibido por `AGENTS.md`.",
                    file="build_rbxlx.py",
                )
            )

        # Comprobar paridad de jefes montados explícitamente vs excluidos de Assets.Bosses
        for tree_key, rel_target in rojo_paths:
            norm = rel_target.replace("\\", "/")
            if norm.startswith("art/Bosses/"):
                parts = norm.split("/")
                if len(parts) >= 3:
                    boss_folder = parts[2]
                    if f'"{boss_folder}"' not in build_src:
                        findings.append(
                            Finding(
                                category="WARNING",
                                code="BOSS_PARITY_MISMATCH",
                                message=(
                                    f"El jefe `{boss_folder}` (`{norm}`) está en `default.project.json` (`{tree_key}`) "
                                    f"pero no figura explícitamente en `build_rbxlx.py` (riesgo de duplicado o faltante offline)."
                                ),
                                file="build_rbxlx.py",
                            )
                        )
            elif tree_key.startswith("DataModel.ReplicatedStorage.GalleryModels."):
                model_name = tree_key.rsplit(".", 1)[-1]
                if f'"{model_name}"' not in build_src and not model_name.endswith("R15"):
                    findings.append(
                        Finding(
                            category="WARNING",
                            code="GALLERY_PARITY_MISMATCH",
                            message=f"`GalleryModels.{model_name}` (`{norm}`) está en `default.project.json` pero no en `build_rbxlx.py`.",
                            file="build_rbxlx.py",
                        )
                    )

    # Contar .rbxmx en art/; en modo rápido (--skip-build) verificar cabecera/cierre XML y marcadores de conflicto
    # sin parsear decenas de MB de MeshData; en modo normal `build_rbxlx.py` ya parsea todos con ElementTree.
    rbxmx_files = sorted((ROOT / "art").rglob("*.rbxmx")) if (ROOT / "art").is_dir() else []
    if not run_offline_build:
        for rx in rbxmx_files:
            rel = rx.relative_to(ROOT).as_posix()
            try:
                with rx.open("rb") as fh:
                    head = fh.read(4096).decode("utf-8", errors="replace")
                    fh.seek(max(0, rx.stat().st_size - 2048))
                    tail = fh.read(2048).decode("utf-8", errors="replace")
                if "<Item " not in head and "<Item>" not in head:
                    findings.append(
                        Finding(
                            category="BLOCKER",
                            code="INVALID_RBXMX_ROOT",
                            message=f"`{rel}` no contiene ningún nodo `<Item>` en su cabecera.",
                            file=rel,
                        )
                    )
                if "</roblox>" not in tail:
                    findings.append(
                        Finding(
                            category="BLOCKER",
                            code="CORRUPT_RBXMX_XML",
                            message=f"`{rel}` parece truncado (falta cierre `</roblox>`).",
                            file=rel,
                        )
                    )
            except OSError as exc:
                findings.append(
                    Finding(
                        category="BLOCKER",
                        code="CORRUPT_RBXMX_XML",
                        message=f"No se pudo leer `{rel}`: {exc}",
                        file=rel,
                    )
                )

    build_ok: bool | None = None
    build_output = ""
    if run_offline_build and build_py.is_file():
        proc = subprocess.run(
            [sys.executable, str(build_py)],
            cwd=ROOT,
            text=True,
            encoding="utf-8",
            errors="replace",
            capture_output=True,
            check=False,
        )
        build_ok = proc.returncode == 0
        build_output = (proc.stdout + "\n" + proc.stderr).strip()
        if not build_ok:
            findings.append(
                Finding(
                    category="BLOCKER",
                    code="BUILD_RBXLX_FAILED",
                    message=f"`python build_rbxlx.py` falló con código {proc.returncode}: {build_output[:400]}",
                    file="build_rbxlx.py",
                )
            )

    return {
        "rojo_paths_checked": len(rojo_paths),
        "rbxmx_files_checked": len(rbxmx_files),
        "offline_build_passed": build_ok,
        "offline_build_output": build_output,
    }


def print_human_report(summary: dict[str, object], findings: list[Finding]) -> None:
    print("=" * 72)
    print("AUDITORIA PRE-MERGE / PROYECTO — SalvandoDimensiones")
    print("=" * 72)

    git_info = summary.get("git", {})
    if isinstance(git_info, dict):
        print(
            f"Rama actual: {git_info.get('current_branch')} | "
            f"Modificados: {git_info.get('modified_count')} | "
            f"Sin seguimiento: {git_info.get('untracked_count')}"
        )

    merge_info = summary.get("merge_simulation")
    if isinstance(merge_info, dict) and merge_info.get("resolved"):
        print(
            f"Simulación merge: {merge_info.get('source_ref')} -> {merge_info.get('target_ref')} | "
            f"Commits a integrar: {merge_info.get('commits_to_merge')} | "
            f"Archivos solapados: {len(merge_info.get('overlapping_files', []))} | "
            f"Conflictos previstos: {len(merge_info.get('predicted_conflicts', []))}"
        )

    luau_info = summary.get("luau", {})
    rojo_info = summary.get("rojo_and_build", {})
    if isinstance(luau_info, dict) and isinstance(rojo_info, dict):
        print(
            f"Luau verificados: {luau_info.get('luau_files_checked')} | "
            f"Rutas Rojo: {rojo_info.get('rojo_paths_checked')} | "
            f"Modelos .rbxmx: {rojo_info.get('rbxmx_files_checked')} | "
            f"build_rbxlx.py: {rojo_info.get('offline_build_passed')}"
        )
    print("-" * 72)

    blockers = [f for f in findings if f.category == "BLOCKER"]
    autofix = [f for f in findings if f.category == "AUTO_FIX"]
    warnings = [f for f in findings if f.category == "WARNING"]

    if not findings:
        print("OK: 0 bloqueantes, 0 auto-corregibles, 0 advertencias. Listo para merge.")
        return

    for label, group in (
        ("[BLOQUEANTE / AVISAR AL USUARIO]", blockers),
        ("[AUTO-CORREGIBLE POR EL AGENTE]", autofix),
        ("[ADVERTENCIA]", warnings),
    ):
        if not group:
            continue
        print(f"\n{label} ({len(group)}):")
        for item in group:
            loc = f" ({item.file})" if item.file else ""
            print(f"  - [{item.code}]{loc}: {item.message}")
            if item.hint:
                print(f"      Acción: {item.hint}")


def main() -> int:
    parser = argparse.ArgumentParser(description="Auditoría pre-merge y validación integral de SalvandoDimensiones.")
    parser.add_argument("--source", help="Rama origen que se desea fusionar (ej. Aguero, Alejandro, origin/main).")
    parser.add_argument("--target", help="Rama destino donde se aplicará el merge (por defecto HEAD actual).")
    parser.add_argument(
        "--require-clean",
        action="store_true",
        help="Marca como BLOQUEANTE si el árbol de trabajo actual tiene cambios sin commit.",
    )
    parser.add_argument(
        "--fix-strict",
        action="store_true",
        help="Inserta automáticamente `--!strict` al inicio de los archivos `.luau` en `src/` que no lo tengan.",
    )
    parser.add_argument(
        "--skip-build",
        action="store_true",
        help="Omite la ejecución de `python build_rbxlx.py` (útil para diagnósticos rápidos).",
    )
    parser.add_argument("--json", action="store_true", help="Imprime el reporte completo en formato JSON.")
    args = parser.parse_args()

    findings: list[Finding] = []
    git_summary = check_git_workspace(findings, require_clean=args.require_clean)

    merge_summary: dict[str, object] | None = None
    if args.source:
        target_branch = args.target or str(git_summary.get("current_branch", "HEAD"))
        merge_summary = simulate_branch_merge(args.source, target_branch, findings)

    luau_summary = check_src_luau(findings, fix_strict=args.fix_strict)
    rojo_summary = check_rojo_and_build(findings, run_offline_build=not args.skip_build)

    summary: dict[str, object] = {
        "git": git_summary,
        "merge_simulation": merge_summary,
        "luau": luau_summary,
        "rojo_and_build": rojo_summary,
        "counts": {
            "blocker": sum(1 for f in findings if f.category == "BLOCKER"),
            "auto_fix": sum(1 for f in findings if f.category == "AUTO_FIX"),
            "warning": sum(1 for f in findings if f.category == "WARNING"),
        },
        "findings": [asdict(f) for f in findings],
    }

    if args.json:
        print(json.dumps(summary, ensure_ascii=False, indent=2))
    else:
        print_human_report(summary, findings)

    has_failures = any(f.category in {"BLOCKER", "AUTO_FIX"} for f in findings)
    return 1 if has_failures else 0


if __name__ == "__main__":
    raise SystemExit(main())
