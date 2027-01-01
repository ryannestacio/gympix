import { createHash, randomBytes, scrypt, timingSafeEqual } from 'node:crypto';
import { promisify } from 'node:util';

const derive = promisify(scrypt);
const digest = value => createHash('sha256').update(value).digest('hex');
const validId = s => typeof s === 'string' && /^[^/\x00-\x1f]{1,256}$/.test(s) && !/^\.{1,2}$/.test(s);
const active = d => d && (d.ativo ?? true) === true &&
  ['ativo', 'active', 'enabled'].includes(d.status ?? 'ativo');
export const keyOf = s => typeof s === 'string' ? s.trim().toUpperCase().replaceAll('/', '_') : '';
const windowMs = 15 * 60_000;

export function projection(d, tenantId, alunoId) {
  const pagamentos = {};
  for (const [competencia, p] of Object.entries(d.pagamentos ?? {})) {
    if (!/^\d{4}-\d{2}$/.test(competencia) || !p) continue;
    pagamentos[competencia] = {
      competencia, status: String(p.status ?? 'pendente'), valor: Number(p.valor ?? d.mensalidade),
      diaVencimento: Number(p.diaVencimento ?? d.diaVencimento), pagoEm: p.pagoEm ?? null,
    };
  }
  return {
    tenantId, alunoId, nome: String(d.nome ?? ''), matricula: String(d.matricula),
    criadoEm: d.createdAt ?? d.criadoEm ?? null, ativo: !!active(d), pagamentos,
    mensalidade: Number(d.mensalidade ?? 0), diaVencimento: Number(d.diaVencimento ?? 1),
  };
}

function response(view, pix, token, expiresAt) {
  view.criadoEm = view.criadoEm?.toMillis?.() ?? null;
  for (const p of Object.values(view.pagamentos)) p.pagoEm = p.pagoEm?.toMillis?.() ?? null;
  return { aluno: view, token, expiresAt, pixCode: pix?.pixCode ?? null };
}

// A failed attempt returns null so that its counter is committed.
export async function handlePortal(db, body, uid) {
  const { action, tenantId, matricula, senha, code, token } = body ?? {};
  const key = keyOf(matricula);
  if (!validId(tenantId) || !validId(key) ||
      !['issue','activate','login','restore','logout'].includes(action)) return null;
  if (action === 'issue' && !validId(uid)) return null;
  const root = db.collection('tenants').doc(tenantId);
  return db.runTransaction(async tx => {
    const get = async ref => (await tx.get(ref)).data();
    if (action === 'issue') {
      const member = await get(db.collection('user_tenants').doc(uid));
      if (!active(member) || (member.ativo == null && member.status == null) ||
          member.role !== 'owner' || member.tenantId !== tenantId) return null;
    }
    const tenant = await get(root);
    if (!active(tenant) || (tenant.ativo == null && tenant.status == null)) return null;
    const viewRef = root.collection('portal_alunos').doc(key);
    const view = await get(viewRef);
    const id = action === 'issue' ? body.alunoId : view?.alunoId;
    if (!validId(id) || (view?.alunoId && view.alunoId !== id)) return null;
    if (action !== 'issue' && (!active(view) || view.tenantId !== tenantId ||
        keyOf(view.matricula) !== key)) return null;
    const ref = root.collection('portal_credentials').doc(id);
    const aluno = await get(root.collection('alunos').doc(id));
    if (!active(aluno) || keyOf(aluno.matricula) !== key ||
        (aluno.tenantId && aluno.tenantId !== tenantId)) return null;
    const now = Date.now();
    if (action === 'issue') {
      // A matrícula antiga pode não ter projeção. Atualize só o aluno confirmado.
      tx.set(viewRef, projection(aluno, tenantId, id));
      const activation = randomBytes(16).toString('hex');
      tx.set(ref, { key, activation: digest(activation), validUntil: now + windowMs });
      return { code: activation };
    }
    const account = await get(ref);
    if (!account || account.key !== key) return null;
    const data = () => projection(view, tenantId, id);
    const pix = () => get(root.collection('config').doc('pix'));
    if (action === 'restore' || action === 'logout') {
      if (typeof token !== 'string' || account.session !== digest(token) ||
          !(account.expiresAt > now)) return null;
      if (action === 'restore') return response(data(), await pix(), token, account.expiresAt);
      tx.update(ref, { session: null, expiresAt: 0 });
      return { ok: true };
    }
    const until = account.until > now ? account.until : now + windowMs;
    const attempts = until === account.until ? account.attempts : 0;
    if (attempts >= 5) return null;
    const fail = () => {
      tx.update(ref, { until, attempts: attempts + 1 });
      return null;
    };
    if (typeof senha !== 'string' || senha.trim().length < 10 || senha.length > 128 ||
        keyOf(senha) === key) return fail();
    const activating = action === 'activate';
    if (activating && (typeof code !== 'string' || account.activation !== digest(code) ||
        !(account.validUntil > now))) return fail();
    if (!activating && !account.hash) return fail();
    const salt = activating ? randomBytes(16).toString('hex') : account.salt;
    const hash = await derive(senha, salt, 64, { N: 32768, r: 8, p: 3, maxmem: 64 * 1024 ** 2 });
    if (!activating && !timingSafeEqual(hash, Buffer.from(account.hash, 'hex'))) return fail();
    const next = randomBytes(32).toString('hex');
    const expiresAt = now + 3_600_000;
    const result = response(data(), await pix(), next, expiresAt);
    tx.set(ref, { key, hash: hash.toString('hex'), salt, session: digest(next), expiresAt });
    return result;
  });
}
