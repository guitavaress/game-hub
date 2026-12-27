import test from 'node:test';
import assert from 'node:assert/strict';
import { mkdirSync, mkdtempSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { acharFoto, donoDaPasta, lerFotos } from './fotos.js';

const subetapas = [
  { id: '9.1', nome: 'As peças da vila' },
  { id: '9.2', nome: 'A vila no lugar' },
  { id: '9.3', nome: 'O castelo e a estante' },
  { id: '9.4', nome: 'O mapa' },
];

test('a pasta acha a subetapa pelo número, pela entrega ou pelo nome', () => {
  const entregas = new Map([['9.2', 'veja `C:\\x\\fase-9\\casas\\` agora']]);
  assert.equal(donoDaPasta('mapa-9.4', subetapas, entregas), '9.4');
  assert.equal(donoDaPasta('casas', subetapas, entregas), '9.2');
  assert.equal(donoDaPasta('castelo', subetapas, entregas), '9.3');
  assert.equal(donoDaPasta('vila', subetapas, entregas), '', 'duas subetapas com "vila": fica de fora');
  assert.equal(donoDaPasta('casa', subetapas, entregas), '', '"casa" não é "casas"');
});

test('lê a última leva e não deixa sair da pasta', () => {
  const raiz = mkdtempSync(join(tmpdir(), 'fotos-'));
  try {
    const p = join(raiz, 'fotos', 'fase-9', 'castelo');
    mkdirSync(p, { recursive: true });
    for (const n of ['1_porta_13h.png', '1_porta_22h.png', '2_sala_22h.png', 'folha.png', 'nota.txt']) writeFileSync(join(p, n), 'x');
    writeFileSync(join(raiz, 'segredo.png'), 'x');
    const fotos = join(raiz, 'fotos');
    const { '9.3': c } = lerFotos(fotos, { numero: '9', subetapas });
    assert.equal(c.total, 3);
    assert.deepEqual(c.fotos.map((f) => f.legenda), ['porta 22h', 'sala 22h']);
    assert.ok(acharFoto(fotos, 'fase-9/castelo/2_sala_22h.png'));
    assert.equal(acharFoto(fotos, '../segredo.png'), null);
    assert.equal(acharFoto(fotos, 'fase-9/castelo/nota.txt'), null);
    assert.equal(acharFoto('', 'fase-9/castelo/2_sala_22h.png'), null);
    assert.deepEqual(lerFotos('', { numero: '9', subetapas }), {});
  } finally {
    rmSync(raiz, { recursive: true, force: true });
  }
});
