import { test, after } from 'node:test';
import assert from 'node:assert/strict';
import { initializeApp, deleteApp } from 'firebase-admin/app';
import { getFirestore } from 'firebase-admin/firestore';
import { handlePortal } from './portal.js';
import { migratePage } from './migration.js';

assert.match(process.env.FIRESTORE_EMULATOR_HOST ?? '', /^(127\.0\.0\.1|localhost):\d+$/);
const app = initializeApp({ projectId: 'demo-gympix' });
const db = getFirestore(app);
after(() => deleteApp(app));

async function fixture(tenantId) {
  const root = db.collection('tenants').doc(tenantId);
  await root.set({ ativo:true });
  await db.doc('user_tenants/' + tenantId).set({ tenantId, role:'owner', ativo:true });
  for (const id of ['01','02']) {
    await root.collection('alunos').doc(id).set({
      nome:'Demo', matricula:id, ativo:true, senha:id, senhaHash:'old', telefone:'private',
      mensalidade:52.43, pagamentos:{ '2026-10':{ status:'pago', observacao:'private' } },
    });
  }
  assert.deepEqual(await migratePage(db,tenantId,1),{done:false,writes:3});
  assert.deepEqual(await migratePage(db,tenantId),{done:true,writes:3});
  const run = (action, args={}, uid) => handlePortal(db, { action, tenantId,
    matricula:'01', alunoId:'01', senha:'teste-portal', ...args }, uid);
  return { root, run };
}

test('owner can activate one legacy student without a bulk migration', async () => {
  const {root,run} = await fixture('legacy');
  const projection = root.collection('portal_alunos').doc('01');
  await projection.delete();
  await root.collection('alunos').doc('01').update({senha:'old',observacao:'private'});
  assert.equal(await run('login'),null);
  assert.equal(await run('issue',{alunoId:'02'},'legacy'),null);
  assert.equal((await projection.get()).exists,false);
  const code = await run('issue',{},'legacy');
  const data = (await projection.get()).data();
  assert.equal(data.alunoId,'01');
  for (const field of ['senha','senhaHash','observacao','telefone']) assert.equal(data[field],undefined);
  assert.ok((await run('activate',code)).token);
});

test('migration resumes, removes legacy credentials and never resets accounts', async () => {
  const {root,run} = await fixture('migration');
  const doc = root.collection('alunos').doc('01');
  assert.equal((await doc.get()).get('senha'),undefined);
  assert.equal((await doc.get()).get('senhaHash'),undefined);
  assert.equal(await run('login',{senha:'01'}),null);
  const activation = await run('issue',{},'migration');
  assert.deepEqual(await migratePage(db,'migration'),{done:true,writes:0});
  assert.ok((await run('activate',activation)).token);
  await doc.update({ nome:'New name' });
  assert.ok((await run('login')).token);
});

test('owner activation, privacy, tenant and student isolation, expiry, logout and reset', async () => {
  const {root,run} = await fixture('firstGym');
  const other = await fixture('secondGym');
  assert.equal(await run('issue',{},'secondGym'),null);
  assert.equal(await run('issue'),null);
  await db.doc('user_tenants/staff').set({tenantId:'firstGym',ativo:true,role:'staff'});
  assert.equal(await run('issue',{},'staff'),null);
  await db.doc('user_tenants/inactive').set({tenantId:'firstGym',ativo:false,role:'owner'});
  assert.equal(await run('issue',{},'inactive'),null);
  await root.collection('config').doc('pix').set({pixCode:'demo',private:'hidden'});
  const activation = await run('issue',{},'firstGym');
  const session = await run('activate', activation);
  assert.equal(session.pixCode,'demo');
  assert.equal(session.private,undefined);
  assert.equal(session.aluno.telefone,undefined);
  assert.equal(session.aluno.senhaHash,undefined);
  assert.equal(session.aluno.pagamentos['2026-10'].observacao,undefined);
  assert.equal(await run('activate',activation),null);
  const args = {token:session.token};
  assert.ok(await run('restore',args));
  assert.equal(await run('restore',{...args,matricula:'02'}),null);
  assert.equal(await other.run('restore',args),null);
  const aluno = root.collection('alunos').doc('01');
  await aluno.update({ativo:false});
  assert.equal(await run('restore',args),null);
  await aluno.update({ativo:true});
  assert.ok(await run('logout',args));
  assert.equal(await run('restore',args),null);
  const next = await run('login');
  const cred = root.collection('portal_credentials').doc('01');
  await cred.update({expiresAt:1});
  assert.equal(await run('restore',{token:next.token}),null);
  const expired = await run('issue',{},'firstGym');
  await cred.update({validUntil:1});
  assert.equal(await run('activate',expired),null);
  const reset = await run('issue',{},'firstGym');
  assert.equal(await run('login'),null);
  assert.ok(await run('activate',{...reset,senha:'new-password'}));
  await root.update({ativo:false});
  assert.equal(await run('login',{senha:'new-password'}),null);
});

test('five failures block further attempts until window ends',async()=>{
  const {root,run}=await fixture('throttle');
  const code=await run('issue',{},'throttle');
  for(let i=0;i<5;i++) assert.equal(await run('activate',{code:'wrong'}),null);
  assert.equal(await run('activate',code),null);
  await root.collection('portal_credentials').doc('01').update({until:1});
  assert.ok(await run('activate',code));
});
