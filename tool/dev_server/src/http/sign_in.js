// Who asks. A pretend sign-in: the user is whatever follows `dev-`.

import { tokenInvalid } from './api_error.js';

const TOKEN = /^Bearer dev-([\w-]{1,64})$/;

export function userOf({ authorization = '' }) {
  const uid = TOKEN.exec(authorization)?.[1];
  if (!uid) throw tokenInvalid('A token of this server is `dev-` and a name');
  return uid;
}
