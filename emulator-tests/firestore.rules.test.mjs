import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { after, before, beforeEach, describe, test } from 'node:test';

import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import {
  collection,
  deleteDoc,
  doc,
  getDoc,
  getDocs,
  limit,
  query,
  setDoc,
  updateDoc,
  writeBatch,
} from 'firebase/firestore';

const PROJECT_ID = 'demo-gympix';
const FIRESTORE_HOST = '127.0.0.1';
const FIRESTORE_PORT = 8080;

let testEnv;

function authedDb(uid) {
  return testEnv.authenticatedContext(uid).firestore();
}

async function seedTenantMembership({
  uid,
  tenantId = uid,
  role = 'owner',
  memberAtivo = true,
  memberStatus = 'ativo',
  tenantAtivo = true,
  tenantStatus = 'ativo',
}) {
  await testEnv.withSecurityRulesDisabled(async (context) => {
    const adminDb = context.firestore();
    await setDoc(doc(adminDb, 'user_tenants', uid), {
      tenantId,
      role,
      ativo: memberAtivo,
      status: memberStatus,
      createdAt: new Date(),
      updatedAt: new Date(),
    });
    await setDoc(doc(adminDb, 'tenants', tenantId), {
      tenantId,
      nome: `Tenant ${tenantId}`,
      ativo: tenantAtivo,
      status: tenantStatus,
      createdAt: new Date(),
      updatedAt: new Date(),
    });
  });
}

before(async () => {
  const rules = readFileSync('firestore.rules', 'utf8');
  testEnv = await initializeTestEnvironment({
    projectId: PROJECT_ID,
    firestore: {
      host: FIRESTORE_HOST,
      port: FIRESTORE_PORT,
      rules,
    },
  });
});

after(async () => {
  await testEnv.cleanup();
});

beforeEach(async () => {
  await testEnv.clearFirestore();
});

describe('Firestore security rules (multi-tenant)', () => {
  test('deny reads for unauthenticated users on protected collections and deny exact get on portal_alunos', async () => {
    await seedTenantMembership({ uid: 'tenant_admin' });
    await testEnv.withSecurityRulesDisabled(async (context) => {
      const adminDb = context.firestore();
      await setDoc(doc(adminDb, 'tenants', 'tenant_admin', 'alunos', 'a1'), {
        tenantId: 'tenant_admin',
        nome: 'Aluno Privado',
        telefone: '82999999999',
      });
      await setDoc(doc(adminDb, 'tenants', 'tenant_admin', 'portal_alunos', '0001'), {
        tenantId: 'tenant_admin',
        alunoId: 'a1',
        nome: 'Aluno Privado',
        matricula: '0001',
        senhaHash: 'sha256$abc',
      });
    });

    const db = testEnv.unauthenticatedContext().firestore();

    await assertSucceeds(getDoc(doc(db, 'tenants', 'tenant_admin')));
    await assertFails(getDoc(doc(db, 'user_tenants', 'tenant_admin')));
    await assertFails(getDoc(doc(db, 'tenants', 'tenant_admin', 'alunos', 'a1')));
    await assertFails(
      getDocs(query(collection(db, 'tenants', 'tenant_admin', 'alunos'), limit(1))),
    );
    await assertFails(
      getDoc(doc(db, 'tenants', 'tenant_admin', 'portal_alunos', '0001')),
    );
    await assertFails(
      getDocs(query(collection(db, 'tenants', 'tenant_admin', 'portal_alunos'), limit(1))),
    );
  });

  test('allow bootstrap create for own tenant and own membership', async () => {
    const uid = 'owner_bootstrap';
    const db = authedDb(uid);

    await assertSucceeds(
      setDoc(doc(db, 'tenants', uid), {
        tenantId: uid,
        nome: 'Meu tenant',
        ativo: true,
        status: 'ativo',
      }),
    );

    await assertSucceeds(
      setDoc(doc(db, 'user_tenants', uid), {
        tenantId: uid,
        role: 'owner',
        ativo: true,
        status: 'ativo',
      }),
    );

    await assertSucceeds(
      setDoc(doc(db, 'tenants', uid, 'config', 'app'), {
        tenantId: uid,
        ativo: true,
        status: 'ativo',
      }),
    );
    await assertSucceeds(
      setDoc(doc(db, 'tenants', uid, 'config', 'pix'), {
        tenantId: uid,
        ativo: true,
        status: 'ativo',
      }),
    );
  });

  test('deny bootstrap writes outside allowed docs', async () => {
    const uid = 'owner_bootstrap';
    const db = authedDb(uid);

    await assertFails(
      setDoc(doc(db, 'user_tenants', 'other_uid'), {
        tenantId: uid,
        role: 'owner',
        ativo: true,
        status: 'ativo',
      }),
    );

    await assertFails(
      setDoc(doc(db, 'tenants', uid, 'config', 'secreto'), {
        tenantId: uid,
        ativo: true,
        status: 'ativo',
      }),
    );
  });

  test('allow tenant member to CRUD allowed resources in own tenant', async () => {
    const uid = 'alice';
    const tenantId = 'tenant_admin';
    await seedTenantMembership({ uid, tenantId });
    const db = authedDb(uid);

    await assertSucceeds(getDoc(doc(db, 'tenants', tenantId)));

    const alunoRef = doc(db, 'tenants', tenantId, 'alunos', 'aluno_1');
    await assertSucceeds(
      setDoc(alunoRef, {
        tenantId,
        nome: 'Aluno 1',
        diaVencimento: 10,
        mensalidade: 100,
        ativo: true,
        status: 'ativo',
      }),
    );
    await assertSucceeds(updateDoc(alunoRef, { observacao: 'ok' }));
    await assertSucceeds(getDoc(alunoRef));

    await assertSucceeds(
      setDoc(doc(db, 'tenants', tenantId, 'config', 'app'), {
        tenantId,
        ativo: true,
        status: 'ativo',
      }),
    );

    await assertSucceeds(
      setDoc(doc(db, 'tenants', tenantId, 'cobranca_push_queue', 'job_1'), {
        tenantId,
        mensagem: 'teste',
      }),
    );
  });

  test('deny cross-tenant access', async () => {
    await seedTenantMembership({ uid: 'alice', tenantId: 'tenant_a' });
    await seedTenantMembership({ uid: 'bob', tenantId: 'tenant_b' });
    const aliceDb = authedDb('alice');

    await assertSucceeds(getDoc(doc(aliceDb, 'tenants', 'tenant_b')));
    await assertFails(
      setDoc(doc(aliceDb, 'tenants', 'tenant_b', 'alunos', 'a1'), {
        tenantId: 'tenant_b',
        nome: 'Invasao',
      }),
    );
  });

  test('deny writes when tenantId field does not match route tenant', async () => {
    const uid = 'alice';
    const tenantId = 'tenant_admin';
    await seedTenantMembership({ uid, tenantId });
    const db = authedDb(uid);

    await assertFails(
      setDoc(doc(db, 'tenants', tenantId, 'alunos', 'aluno_bad'), {
        tenantId: 'tenant_outro',
        nome: 'Aluno invalido',
      }),
    );

    await assertFails(
      setDoc(doc(db, 'tenants', tenantId, 'cobranca_push_queue', 'job_bad'), {
        tenantId: 'tenant_outro',
      }),
    );
  });

  test('deny delete operations for protected collections', async () => {
    const uid = 'alice';
    const tenantId = 'tenant_admin';
    await seedTenantMembership({ uid, tenantId });

    await testEnv.withSecurityRulesDisabled(async (context) => {
      const adminDb = context.firestore();
      await setDoc(doc(adminDb, 'tenants', tenantId, 'alunos', 'aluno_1'), {
        tenantId,
        nome: 'Aluno 1',
      });
    });

    const db = authedDb(uid);
    await assertFails(deleteDoc(doc(db, 'tenants', tenantId, 'alunos', 'aluno_1')));
    await assertFails(deleteDoc(doc(db, 'tenants', tenantId)));
  });

  test('deny access when membership is inactive', async () => {
    const uid = 'alice';
    const tenantId = 'tenant_admin';
    await seedTenantMembership({
      uid,
      tenantId,
      memberAtivo: false,
      memberStatus: 'inativo',
    });
    const db = authedDb(uid);

    await assertSucceeds(getDoc(doc(db, 'tenants', tenantId)));
    await assertFails(
      setDoc(doc(db, 'tenants', tenantId, 'alunos', 'aluno_1'), {
        tenantId,
        nome: 'Aluno 1',
      }),
    );
  });

  test('deny list on user_tenants even for authenticated user', async () => {
    const uid = 'alice';
    await seedTenantMembership({ uid, tenantId: 'tenant_admin' });
    const db = authedDb(uid);

    const q = query(collection(db, 'user_tenants'), limit(1));
    await assertFails(getDocs(q));
  });

  test('allow own user_tenants get and deny others', async () => {
    await seedTenantMembership({ uid: 'alice', tenantId: 'tenant_admin' });
    await seedTenantMembership({ uid: 'bob', tenantId: 'tenant_admin' });
    const aliceDb = authedDb('alice');

    await assertSucceeds(getDoc(doc(aliceDb, 'user_tenants', 'alice')));
    await assertFails(getDoc(doc(aliceDb, 'user_tenants', 'bob')));
  });

  for (const role of ['owner','admin','staff']) {
    test('Pix permissions for ' + role, async () => {
      const uid = 'member_' + role;
      await seedTenantMembership({uid,role,tenantId:'gym'});
      const db=authedDb(uid);
      const pix=doc(db,'tenants/gym/config/pix');
      const check=role==='owner'?assertSucceeds:assertFails;
      await check(setDoc(pix,{tenantId:'gym',pixCode:'demo'}));
      await testEnv.withSecurityRulesDisabled(ctx=>setDoc(doc(ctx.firestore(),'tenants/gym/config/pix'),{tenantId:'gym'}));
      await check(updateDoc(pix,{pixCode:'new'}));
      await assertSucceeds(getDoc(pix));
      await assertFails(updateDoc(pix,{unexpected:1}));
      await assertSucceeds(updateDoc(doc(db,'tenants/gym'),{nextMatriculaCounter:42}));
      await assertFails(updateDoc(doc(db,'tenants/gym'),{nextMatriculaCounter:41}));
      await assertFails(updateDoc(doc(db,'tenants/gym'),{ativo:false}));
      await assertFails(setDoc(doc(db,'tenants/gym/alunos/a'),{senha:'forbidden'}));
      await assertFails(getDoc(doc(db,'tenants/gym/portal_credentials/a')));
      await assertFails(getDoc(doc(db,'tenants/another/portal_alunos/001')));
    });
  }
  test('inactive owner cannot change Pix',async()=>{
    await seedTenantMembership({uid:'old',memberAtivo:false});
    await assertFails(setDoc(doc(authedDb('old'),'tenants/old/config/pix'),{pixCode:'new'}));
  });

  test('deny member to update tenant and config even when membership/tenant is inactive', async () => {
    const uid = 'member_inactive';
    const tenantId = 'tenant_inactive';
    await seedTenantMembership({
      uid,
      tenantId,
      role: 'staff',
      memberAtivo: false,
      memberStatus: 'inativo',
      tenantAtivo: false,
      tenantStatus: 'inativo',
    });
    const db = authedDb(uid);

    await assertFails(
      updateDoc(doc(db, 'tenants', tenantId), {
        nome: 'Nome Atualizado',
      }),
    );

    await testEnv.withSecurityRulesDisabled(async (context) => {
      const adminDb = context.firestore();
      await setDoc(doc(adminDb, 'tenants', tenantId, 'config', 'app'), {
        tenantId,
        tema: 'dark',
      });
    });

    await assertFails(
      updateDoc(doc(db, 'tenants', tenantId, 'config', 'app'), {
        tema: 'light',
      }),
    );
  });
});

test('sanity: environment initialized', () => {
  assert.ok(testEnv);
});

test('atomic bootstrap and private Pix', async () => {
  const db = authedDb('first');
  const batch = writeBatch(db);
  const base = {tenantId:'first', ativo:true};
  batch.set(doc(db,'user_tenants/first'), {...base, role:'owner'});
  batch.set(doc(db,'tenants/first'), base);
  batch.set(doc(db,'tenants/first/config/pix'), {...base,pixCode:''});
  batch.set(doc(db,'tenants/first/config/app'), base);
  await assertSucceeds(batch.commit());
  await assertFails(getDoc(doc(testEnv.unauthenticatedContext().firestore(),'tenants/first/config/pix')));
  await assertFails(updateDoc(doc(authedDb('other'),'tenants/first/config/pix'),{pixCode:'x'}));
});

test('Pix requires active academy even for its active owner', async () => {
  await seedTenantMembership({uid:'boss',tenantAtivo:false});
  const db=authedDb('boss');
  await assertFails(setDoc(doc(db,'tenants/boss/config/pix'),{pixCode:'test'}));
  await assertFails(updateDoc(doc(db,'tenants/boss'),{ativo:true}));
  await seedTenantMembership({uid:'boss',tenantStatus:'inativo'});
  await assertFails(setDoc(doc(db,'tenants/boss/config/pix'),{pixCode:'test'}));
});

test('atomic student creation and private projections preserve the other enrollment', async () => {
  await seedTenantMembership({uid:'team',role:'staff',tenantId:'gym'});
  const db=authedDb('team');
  const create = key => {
    const batch=writeBatch(db);
    const data={tenantId:'gym',alunoId:key,matricula:key,ativo:true};
    batch.set(doc(db,'tenants/gym/alunos/'+key),{...data,telefone:'private'});
    batch.set(doc(db,'tenants/gym/portal_alunos/'+key),data);
    return batch.commit();
  };
  await assertSucceeds(create('01'));
  const first=doc(db,'tenants/gym/portal_alunos/01');
  const original=(await getDoc(first)).data();
  await assertSucceeds(create('02'));
  assert.deepEqual((await getDoc(first)).data(),original);
  await assertFails(updateDoc(first,{senhaHash:'legacy'}));
  await assertFails(updateDoc(first,{telefone:'private'}));
  await assertFails(setDoc(doc(db,'tenants/gym/portal_credentials/01'),{key:'01'}));
});
