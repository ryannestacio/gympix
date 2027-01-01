import { initializeApp } from 'firebase-admin/app';
import { getAuth } from 'firebase-admin/auth';
import { getFirestore } from 'firebase-admin/firestore';
import { onRequest } from 'firebase-functions/v2/https';
import { handlePortal } from './portal.js';

initializeApp();
export const portal = onRequest({
  cors: ['https://gympixapp.web.app', 'https://gympixapp.firebaseapp.com', /^http:\/\/(localhost|127\.0\.0\.1):\d+$/],
  region: 'us-central1', memory: '512MiB', concurrency: 4, maxInstances: 5,
}, async (req, res) => {
  res.set('Cache-Control', 'no-store');
  if (req.method !== 'POST' || !req.is('application/json') || req.rawBody.length > 4096) {
    return res.sendStatus(400);
  }
  let uid;
  if (req.body?.action === 'issue') {
    try {
      const header = req.get('Authorization') ?? '';
      if (!header.startsWith('Bearer ')) return res.sendStatus(401);
      uid = (await getAuth().verifyIdToken(header.slice(7), true)).uid;
    } catch {
      return res.sendStatus(401);
    }
  }
  try {
    const result = await handlePortal(getFirestore(), req.body, uid);
    if (!result) return res.sendStatus(401);
    return res.json(result);
  } catch {
    return res.sendStatus(503);
  }
});
