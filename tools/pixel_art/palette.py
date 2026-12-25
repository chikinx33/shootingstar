"""도트 전투 화면의 색표 (docs/UI_DESIGN_SYSTEM.md '도트 전투').

지면은 (재질, 명암 0~3) 번호로 그리고 낮·밤 색표를 갈아 끼운다.
기체·적·탄·표시는 FIX 한 벌을 낮밤 똑같이 쓴다."""
import numpy as np

DAY = dict(
    grass=['5f7a58', '7f9a68', '93ab74', 'a9bd84'],
    leaf=['34504f', '4c7360', '6b9468', '9cb878'],
    roof=['7a3f4c', 'a4544f', 'c06c58', 'd98d6c'],
    roofb=['3f4a74', '566a94', '7088ac', '94aac4'],
    roofg=['5a4468', '785c84', '94789c', 'b498b4'],
    path=['8f7f8c', 'c2ab9c', 'dcc8b0', 'eeddc4'],
    road=['6a6884', '7f7e98', '8f8ea6', 'c9c4cc'],
    fence=['7d6a80', 'c0a99c', 'e8d6bc', 'f8ecd4'],
    wood=['5d4150', '855c54', 'a87a60', 'c49a74'],
    wall=['8b7688', 'cdb6a6', 'ead8bf', 'f7ead2'],
    glass=['4d5b80', '7d98b4', 'a9c8d0', 'd8ebe4'],
    tramp=['3b3f62', '4b5279', '5f86b0', '8db8cc'],
    sand=['a98a72', 'd8bb8c', 'ead3a2', 'f4e4bc'],
    pink=['8a5270', 'c47c90', 'e4a4a8', 'f6ccc4'],
    white=['8f8aa0', 'd0c8cc', 'f2e9dc', 'fffaf0'],
    toy=['8c3f58', 'd0605c', 'e8b45c', 'f6d98a'],
    fall=['7a3c40', 'b85c3c', 'dc8c44', 'f2c064'],
    fallr=['6a2f44', 'a03e44', 'c85c4c', 'e8906c'],
    roofy=['8a5a3c', 'c88c44', 'e0ac58', 'f4d088'],
    rooft=['2f5f64', '4c8c88', '70aca0', 'a4d0bc'],
    flat=['6a6278', 'a49aa4', 'c4bab8', 'e0d6cc'],
    water=['2f5f8c', '4c8cb8', '74b4d0', 'c0e4e8'],
)
NIGHT = dict(
    grass=['0f1f42', '15294f', '1a325c', '21406b'],
    leaf=['0d1b3c', '16365a', '1f4e72', '35708c'],
    roof=['2a1b48', '40285e', '523570', '6c4a86'],
    roofb=['161f4c', '233064', '30437c', '465c96'],
    roofg=['241a4a', '35275e', '473672', '5f4c8a'],
    path=['2c2a5c', '443f78', '57508c', '6f67a2'],
    road=['171f4c', '1d2658', '232e64', '4a5290'],
    fence=['262450', '4d4680', '6d64a0', '8d85bc'],
    wood=['1f1a44', '352a5c', '483a70', '5f4e86'],
    wall=['1d1d48', '322f66', '423f7a', '56528e'],
    glass=['8a4a2c', 'f0a030', 'ffd050', 'fff0a0'],
    tramp=['10183c', '18224e', '2f5488', '4a7cac'],
    sand=['2c2a58', '443e74', '554d86', '6a6098'],
    pink=['2f2458', '5a3f7c', '7d5a98', '9f7ab0'],
    white=['2f3468', '6a6aa0', '8c8cbc', 'b0b0d4'],
    toy=['2f2050', '5a3468', '6f5a88', '8a78a0'],
    fall=['26163e', '4e2a58', '6e3e66', '8c5a76'],
    fallr=['22143c', '442454', '603460', '7e4c70'],
    roofy=['2e2046', '584066', '705478', '8c7090'],
    rooft=['142850', '22446c', '2f5a80', '4a7896'],
    flat=['20224e', '3a3a6c', '4c4c80', '66669a'],
    water=['0e2050', '1c3f7a', '2c5c98', '6090c0'],
)
MATS = list(DAY)
FIX = dict(
    K='1a1236', q='1c2048', N='343a70', n='7d86a8', W='fff1d8', w='e6cdbc',
    E='e4efdc', e='b4c6c0', O='ff9f2a', Y='ffc45a', D='e87420', d='b8502c',
    P='ff9aa6', p='d8607c', R='e83a48', r='a8264c', H='ff8078', B='6a4350',
    b='4a2c48', G='d99a58', g='9c6244', C='38c8f4', c='1c86c4', S='d8fbff',
    M='ff2484', m='a01468', L='8fd8f0', l='58a8dc', a='3a74b4', T='f4d048',
    t='c88830', v='a094b0', V='6c6090', F='7fd46a', f='3f8f58', A='b06ae8',
    u='6a3aa8', Z='4a4468', z='2e2848')
FIX.update({'U': 'fdfeff', '1': 'ffe24e', '2': 'fff8c8'})
# 밤 방(로비·메뉴·이야기) 남보라 단계: 3이 가장 어둡다. s·h는 살빛.
FIX.update({'3': '0d1036', '4': '161a50', '5': '222668', '6': '343884', '7': '4e4a9c', '8': '7466b8',
            '9': 'a08fd4', '0': '0a0c2c', 's': 'ffd9b0', 'h': 'e8a880', 'i': '6b3f2a', 'j': '1f6a72', 'k': '2f94a0'})


def rgb(h):
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


COL = {k: rgb(v) for k, v in FIX.items()}


def ground_table(night):
    """[불빛 단계][재질*4+명암] → 색. 불빛은 밤에만 켜진다."""
    pal = NIGHT if night else DAY
    base = [rgb(pal[m][t]) for m in MATS for t in range(4)]
    warm = rgb('ffa040')
    out = [base]
    for k in (.20, .44):
        out.append([tuple(round(a + (b - a) * k) for a, b in zip(c, warm))
                    if night else c for c in base])
    return np.array(out, np.uint8)
