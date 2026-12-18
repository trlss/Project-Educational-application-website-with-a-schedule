from pathlib import Path
import re,sys
from reportlab.pdfgen import canvas
from reportlab.pdfbase.ttfonts import TTFont
from reportlab.pdfbase import pdfmetrics
from reportlab.lib.colors import HexColor
from reportlab.lib.pagesizes import A4
from reportlab.platypus import Paragraph
from reportlab.lib.styles import ParagraphStyle
from xml.sax.saxutils import escape
from PIL import Image
from pypdf import PdfReader
root=Path(__file__).resolve().parent
out=Path(sys.argv[1]) if len(sys.argv)>1 else root
out.mkdir(exist_ok=True,parents=True)
for font in ('Regular','Bold'):
 pdfmetrics.registerFont(TTFont(font,str(root.parent/'desktop'/'Fonts'/('Inter-'+font+'.ttf'))))
w,h=A4
blue='#087BBB'
ink='#102E4B'
text='#243F58'
labels=['Инструкция пользователя','Инструменты и защита','Техническое описание','Отчёт о тестировании','Роли и доступ к базе','Памятка разработчика']
for i,path in enumerate(sorted(root.glob('0*.md'))):
 pages=re.split(r'^# ',path.read_text(encoding='utf-8-sig'),flags=re.M)[1:]
 dest=out/(path.stem+'.pdf')
 c=canvas.Canvas(str(dest),pagesize=A4)
 c.setTitle('Кампус · '+labels[i])
 def label(x,y,t,size=10,color=ink,font='Bold'):
  c.setFillColor(HexColor(color)); c.setFont(font,size); c.drawString(x,y,t)
 def rect(x,y,a,b,r,color):
  c.setFillColor(HexColor(color));c.roundRect(x,y,a,b,r,stroke=0,fill=1)
 for nr,page in enumerate(pages,1):
  title,*lines=page.splitlines()
  width=w-84
  rect(0,h-7,w,7,0,blue)
  rect(42,h-54,24,24,6,blue)
  for off in [0,7]:rect(47+off,h-42,6,6,2,'#FFFFFF')
  rect(47,h-49,13,4,2,'#FFFFFF')
  label(74,h-47,"Кампус",14)
  label(285,h-46,labels[i].upper(),9,blue)
  label(42,h-98,title,min(26,26*width/pdfmetrics.stringWidth(title,'Bold',26)))
  c.setStrokeColor(HexColor('#D6E6F2')); c.line(42,44,w-42,44)
  label(42,24,"JornalSW    /    Desktop     •     1.1",9,'#516D84')
  label(w-87,24,f'{nr:02d} / {len(pages):02d}',9,blue)
  def layout(scale,draw):
   y=h-112
   for line in lines:
    if not line.strip():continue
    if line.startswith('!['):
     p=root/line.split('](')[1][:-1]
     iw,ih=Image.open(p).size
     size=min(width,432*scale)
     ht=size*ih/iw
     if draw:
      rect((w-size)/2-3,y-ht-5,size+6,ht+6,5,'#D9E7F2')
      c.drawImage(str(p),(w-size)/2,y-ht-2,width=size,height=ht,mask='auto')
     y-=ht+15
     continue
    head=line.startswith('## ')
    call=line.startswith('> ')
    code=line.startswith('    ')
    sz=(14 if head else 10.1 if call or code else 11)*scale
    pad=12 if call else 0
    if head:y-=7*scale
    p=Paragraph(escape(line.removeprefix('## ').removeprefix('> ').strip()), ParagraphStyle('p',fontName='Bold' if head else 'Regular',fontSize=sz,leading=sz*1.41,textColor=HexColor(blue if head or code else ink if call else text)))
    _,height=p.wrap(width-pad*2,900)
    if draw:
     if call:rect(42,y-height-18,width,height+18,7,'#EAF6FE')
     p.drawOn(c,42+pad,y-height-(8 if call else 0))
    y-=height+(24 if call else 3 if code else 7*scale)
   return y
  scale=1.05
  while layout(scale,False)<53:scale-=.01
  print(path.stem,nr,round(scale,2))
  assert scale>.76
  layout(scale,True)
  c.showPage()
 c.save()
 assert all(len(pg.extract_text())>350 for pg in PdfReader(dest).pages)
