"""Add a static 20px icon descriptor that AOPanel can clone."""
from pathlib import Path
import shutil
import xml.etree.ElementTree as ET

def apply(out):
    out = Path(out)
    widgets = out / 'Widgets'
    source = 'BAAIcon'
    if source:
        tree = ET.parse(widgets / (source + '.(WidgetPanel).xdb'))
        icon = tree.getroot()
    else:
        assets = Path(__file__).resolve().parent / 'panel-assets'
        for p in assets.iterdir():
            shutil.copyfile(p, widgets / 'Textures' / p.name)
        icon = ET.fromstring('<WidgetPanel><Name/><Placement/><BackLayer href="Textures/Myrrh.Stretch.(WidgetLayerSimpleTexture).xdb"/><TransparentInput>true</TransparentInput></WidgetPanel>')
    icon.find('Name').text = 'AOPanelIcon'
    placement = icon.find('Placement')
    placement.clear()
    for axis in ('X', 'Y'):
        node = ET.SubElement(placement, axis)
        ET.SubElement(node, 'Pos').text = '0'
        ET.SubElement(node, 'Size').text = '20'
    visible = icon.find('Visible')
    if visible is None: visible = ET.SubElement(icon, 'Visible')
    visible.text = 'false'
    ET.indent(icon, space='\t')
    ET.ElementTree(icon).write(widgets / 'AOPanelIcon.(WidgetPanel).xdb', encoding='utf-8', xml_declaration=True)
    form_path = widgets / 'MainForm.(WidgetForm).xdb'
    form = ET.parse(form_path)
    children = form.getroot().find('Children')
    href = 'AOPanelIcon.(WidgetPanel).xdb'
    if not any(child.get('href') == href for child in children):
        ET.SubElement(children, 'Item', href=href)
    ET.indent(form, space='\t')
    form.write(form_path, encoding='utf-8', xml_declaration=True)
