# 이야기 배경 -> art/bg. 344x144, 픽셀랩 generate-image-v2 로 뽑은 그림을 그대로 쓴다(규격 글은 px_plan.py 의 SPEC2, SC3)
from PIL import Image
SRC=dict(town='town2_2',guild='guild_1',market='market_2',smith='smith_1',train='train_2',shallow='shallow_2',rain='rain_2',inn='inn_1',shrine='shrine_1',tavern='tavern_2',forest='forest_2',campnight='campnight_2',
 gate='gate_2',deep='deep_1',cliff='cliff_1',tomb='tomb_2',dawn='dawn_2',store='store_2',bridge='bridge_1',shields='shields_1',ritual='ritual_1',exit='exit_2')
for n,f in SRC.items(): im=Image.open(f'pixellab/out/bg3_{f}/img.png').convert('RGB'); assert im.size==(344,144); im.save(f'art/bg/{n}.png')
