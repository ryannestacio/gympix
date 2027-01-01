import { test } from 'node:test';
import assert from 'node:assert/strict';
import { initializeApp, deleteApp } from 'firebase-admin/app';
import { getFirestore } from 'firebase-admin/firestore';

test('HTTP portal uses Auth and Firestore emulators for owner and student', async t => {
  assert.equal(process.env.FIRESTORE_EMULATOR_HOST, '127.0.0.1:8080');
  assert.equal(process.env.FIREBASE_AUTH_EMULATOR_HOST, '127.0.0.1:9099');
  const app = initializeApp({projectId: 'demo-gympix'});
  t.after(() => deleteApp(app));
  const db = getFirestore(app);
  const base = 'http://127.0.0.1:5001/demo-gympix/us-central1/portal';
  const signup = await fetch('http://127.0.0.1:9099/identitytoolkit.googleapis.com/v1/accounts:signUp?key=demo', {
    method: 'POST', headers: {'Content-Type':'application/json'},
    body: JSON.stringify({email:'owner@example.com',password:'test-only-gympix',returnSecureToken:true}),
  });
  assert.equal(signup.status, 200);
  const {localId, idToken} = await signup.json();
  const tenantId = localId;
  const root = db.collection('tenants').doc(tenantId);
  await root.set({ativo:true});
  await db.collection('user_tenants').doc(localId).set({tenantId,ativo:true,role:'owner'});
  const student = {tenantId, matricula:'001', alunoId:'a', nome:'João', ativo:true, mensalidade:63.1};
  await root.collection('alunos').doc('a').set({...student, telefone:'private'});
  await root.collection('config').doc('pix').set({pixCode:'demo@example.com'});
  async function post(action, fields, owner = false, status = 200) {
    const response = await fetch(base, {
      method:'POST',
      headers:{'Content-Type':'application/json', Origin:'https://gympixapp.web.app',
        ...(owner ? {Authorization:'Bearer '+idToken} : {})},
      body: JSON.stringify({tenantId, matricula:'001', action, ...fields}),
    });
    assert.equal(response.status, status, action);
    assert.equal(response.headers.get('cache-control'), 'no-store');
    assert.equal(response.headers.get('access-control-allow-origin'), 'https://gympixapp.web.app');
    if(status === 200) return response.json();
  }
  await post('issue',{alunoId:'a'},false,401);
  const {code} = await post('issue',{alunoId:'a'},true);
  const senha='teste-do-portal';
  const session=await post('activate',{code,senha});
  assert.equal(session.aluno.nome,student.nome);
  assert.equal(session.aluno.telefone,undefined);
  assert.equal(session.pixCode,'demo@example.com');
  const {token}=await post('login',{senha});
  await post('restore',{token});
  await post('logout',{token});
  await post('restore',{token},false,401);
});
