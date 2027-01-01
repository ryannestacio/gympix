import { FieldPath, FieldValue } from 'firebase-admin/firestore';
import { projection, keyOf } from './portal.js';

// Rehearsal only. Never expose this as an HTTP handler.
export async function migratePage(db, tenantId, size = 100) {
  if (!/^(127\.0\.0\.1|localhost):\d+$/.test(process.env.FIRESTORE_EMULATOR_HOST ?? '') ||
      db.projectId !== 'demo-gympix') throw Error('Local demo emulator required');
  const root = db.collection('tenants').doc(tenantId);
  const marker = root.collection('migrations').doc('portal-v2');
  return db.runTransaction(async tx => {
    const state = (await tx.get(marker)).data();
    if (state?.done) return { done: true, writes: 0 };
    let query = root.collection('alunos').orderBy(FieldPath.documentId()).limit(size);
    if (state?.cursor) query = query.startAfter(state.cursor);
    const page = await tx.get(query);
    const seen = new Set();
    const changes = [];
    for (const doc of page.docs) {
      const data = doc.data();
      const key = keyOf(data.matricula);
      if (!key || seen.has(key)) throw Error('Missing or duplicate enrollment');
      seen.add(key);
      const ref = root.collection('portal_alunos').doc(key);
      const old = (await tx.get(ref)).data();
      if (old && old.alunoId !== doc.id) throw Error('Enrollment conflict');
      changes.push({ doc, ref, data });
    }
    let writes = 1;
    for (const { doc, ref, data } of changes) {
      tx.set(ref, projection(data, tenantId, doc.id));
      writes++;
      if ('senha' in data || 'senhaHash' in data) {
        tx.update(doc.ref, { senha: FieldValue.delete(), senhaHash: FieldValue.delete() });
        writes++;
      }
    }
    const done = page.size < size;
    tx.set(marker, { cursor: page.docs.at(-1)?.id ?? state?.cursor ?? null, done });
    return { done, writes };
  });
}
