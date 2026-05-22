from __future__ import annotations

from pathlib import Path
from zipfile import ZipFile, ZIP_DEFLATED


OUTPUT_PATH = Path(r"D:\Documents\New project 3\resumen-contexto-codex-m-electricidad.docx")


CONTENT_TYPES = """<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">
  <Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>
  <Default Extension="xml" ContentType="application/xml"/>
  <Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/>
  <Override PartName="/docProps/core.xml" ContentType="application/vnd.openxmlformats-package.core-properties+xml"/>
  <Override PartName="/docProps/app.xml" ContentType="application/vnd.openxmlformats-officedocument.extended-properties+xml"/>
</Types>
"""


RELS = """<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
  <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/>
  <Relationship Id="rId2" Type="http://schemas.openxmlformats.org/package/2006/relationships/metadata/core-properties" Target="docProps/core.xml"/>
  <Relationship Id="rId3" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/extended-properties" Target="docProps/app.xml"/>
</Relationships>
"""


APP_XML = """<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Properties xmlns="http://schemas.openxmlformats.org/officeDocument/2006/extended-properties"
 xmlns:vt="http://schemas.openxmlformats.org/officeDocument/2006/docPropsVTypes">
  <Application>Codex</Application>
</Properties>
"""


CORE_XML = """<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<cp:coreProperties xmlns:cp="http://schemas.openxmlformats.org/package/2006/metadata/core-properties"
 xmlns:dc="http://purl.org/dc/elements/1.1/"
 xmlns:dcterms="http://purl.org/dc/terms/"
 xmlns:dcmitype="http://purl.org/dc/dcmitype/"
 xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance">
  <dc:title>Resumen de contexto Codex - M-Electricidad</dc:title>
  <dc:creator>Codex</dc:creator>
  <cp:lastModifiedBy>Codex</cp:lastModifiedBy>
</cp:coreProperties>
"""


def xml_escape(text: str) -> str:
    return (
        text.replace("&", "&amp;")
        .replace("<", "&lt;")
        .replace(">", "&gt;")
    )


def paragraph(text: str, bold: bool = False) -> str:
    escaped = xml_escape(text)
    if bold:
        return (
            '<w:p><w:r><w:rPr><w:b/></w:rPr>'
            f'<w:t xml:space="preserve">{escaped}</w:t>'
            '</w:r></w:p>'
        )
    return f'<w:p><w:r><w:t xml:space="preserve">{escaped}</w:t></w:r></w:p>'


def build_document() -> str:
    lines: list[str] = []
    lines.append(paragraph("Resumen de contexto para reutilizar en un nuevo chat", bold=True))
    lines.append(paragraph("Proyecto: sistema content-engine en Codex para M-Electricidad"))
    lines.append(paragraph(""))

    lines.append(paragraph("1. Reglas clave", bold=True))
    rules = [
        "Trabajar el sistema como repo/workspace de Codex, no como chat aislado.",
        "Usar siempre brief de marca reutilizable antes de producir contenido final.",
        "Proponer 2 o 3 ángulos antes de redactar por canal, salvo pedido explícito de ir directo a drafts.",
        "Mantener revisión humana antes de cualquier publicación real.",
        "Separar claramente fuente, ángulos, drafts, review y payload de publicación por cada corrida.",
        "Guardar runtime y ejecuciones bajo content-engine-runtime para no dispersar archivos.",
        "No depender de un solo proveedor cuando el flujo crezca: la lógica del sistema favorece resiliencia.",
        "Mantener secretos fuera de git; usar archivos ejemplo y variables locales.",
        "Adaptar siempre contenido al brief antes que a modas de plataforma.",
        "Para M-Electricidad, priorizar tono profesional, cercano y confiable; evitar sonar soberbio, frío o excesivamente técnico.",
        "Para M-Electricidad, respetar dirección visual basada en naranja #EC7A14, azul #01273A y acento amarillo #F8BD1C.",
        "Usar LinkedIn, Instagram y Facebook como canales activos y priorizados según el brief actual.",
    ]
    for item in rules:
        lines.append(paragraph(f"- {item}"))
    lines.append(paragraph(""))

    lines.append(paragraph("2. Decisiones tomadas", bold=True))
    decisions = [
        "Se creó una guía HTML adaptada a Codex: guia-paso-a-paso-codex.html.",
        "Se decidió implementar una skill real dentro del repo en skills/content-engine en lugar de dejar solo documentación.",
        "La skill quedó estructurada con SKILL.md, metadata openai.yaml, referencias, templates y scripts.",
        "Se agregaron scripts operativos: bootstrap_content_engine.py para preparar el runtime y new_run.py para crear corridas nuevas.",
        "Se creó el runtime local content-engine-runtime con briefs, templates, publish, runs e imágenes.",
        "Se generó una primera corrida real sobre el artículo de Donweb sobre el supuesto declive de ChatGPT en 2026.",
        "En esa corrida se eligió como ángulo principal que el riesgo real no es 'qué IA lidera' sino depender de un solo proveedor.",
        "Luego se trabajó el brief de M-Electricidad y se convirtió al formato técnico usable por la skill.",
        "Se usó la web institucional de M-Electricidad para completar posicionamiento, CTA, redes y dirección visual.",
        "Se decidió usar owner_name = 'Equipo M-Electricidad' para no atar la voz del sistema a una sola persona visible.",
        "Se dejó cerrado el brief con foco en asesoramiento técnico, cercanía comercial, variedad de marcas y respaldo de trayectoria.",
        "Se tomó la presencia pública de M-Electricidad en LinkedIn, Instagram y Facebook como base del ecosistema de canales.",
    ]
    for item in decisions:
        lines.append(paragraph(f"- {item}"))
    lines.append(paragraph(""))

    lines.append(paragraph("3. Estructura actual", bold=True))
    structure = [
        r"Repo raíz: D:\Documents\New project 3",
        "Archivo guía: guia-paso-a-paso-codex.html",
        "Skill principal: skills/content-engine/",
        "Metadata skill: skills/content-engine/agents/openai.yaml",
        "Instrucciones skill: skills/content-engine/SKILL.md",
        "Referencias skill: skills/content-engine/references/channel-playbook.md y publish-handoff.md",
        "Templates skill: skills/content-engine/assets/templates/",
        "Scripts skill: skills/content-engine/scripts/bootstrap_content_engine.py y new_run.py",
        "Runtime del sistema: content-engine-runtime/",
        "Brief técnico actual: content-engine-runtime/briefs/brand-brief.yaml",
        "Formulario español auxiliar: content-engine-runtime/briefs/brand-brief-formulario-es.yaml",
        "Plantillas de runtime: content-engine-runtime/templates/ y content-engine-runtime/publish/",
        "Corrida real creada sobre Donweb: content-engine-runtime/runs/20260513-085946-declive-chatgpt-2026/",
        "Dentro de esa corrida existen source.md, angles.md, drafts.md, review.md y publish-payload.json.",
        "Gitignore actual cubre secretos locales del runtime y carpetas de salida sensibles.",
    ]
    for item in structure:
        lines.append(paragraph(f"- {item}"))
    lines.append(paragraph(""))

    lines.append(paragraph("Estado actual recomendado para continuar", bold=True))
    next_steps = [
        "Rehacer la corrida del artículo de Donweb usando ya el brief cerrado de M-Electricidad.",
        "Generar imagen alineada a la dirección visual de la marca.",
        "Ajustar CTA y tono final por canal antes de publicar.",
        "Si el flujo convence, preparar la automatización diaria o semanal.",
    ]
    for item in next_steps:
        lines.append(paragraph(f"- {item}"))

    body = "".join(lines)
    return f"""<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">
  <w:body>
    {body}
    <w:sectPr>
      <w:pgSz w:w="12240" w:h="15840"/>
      <w:pgMar w:top="1440" w:right="1440" w:bottom="1440" w:left="1440" w:header="708" w:footer="708" w:gutter="0"/>
    </w:sectPr>
  </w:body>
</w:document>
"""


def main() -> None:
    document_xml = build_document()
    OUTPUT_PATH.parent.mkdir(parents=True, exist_ok=True)
    with ZipFile(OUTPUT_PATH, "w", compression=ZIP_DEFLATED) as zf:
        zf.writestr("[Content_Types].xml", CONTENT_TYPES)
        zf.writestr("_rels/.rels", RELS)
        zf.writestr("docProps/app.xml", APP_XML)
        zf.writestr("docProps/core.xml", CORE_XML)
        zf.writestr("word/document.xml", document_xml)
    print(OUTPUT_PATH)


if __name__ == "__main__":
    main()
