import { createClient } from 'npm:@supabase/supabase-js@2';
import { JWT } from 'npm:google-auth-library@^10';

type NotificationRecord = {
  notification_id: number | string;
  student_id: string;
  opportunity_id: number | string;
};

type WebhookPayload = {
  type: 'INSERT';
  table: 'notifications';
  schema: 'public';
  record: NotificationRecord;
};

type FirebaseServiceAccount = {
  project_id: string;
  client_email: string;
  private_key: string;
};

const jsonResponse = (status: number, body: Record<string, unknown>) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { 'Content-Type': 'application/json' },
  });

Deno.serve(async (request) => {
  if (request.method !== 'POST') {
    return jsonResponse(405, { error: 'method_not_allowed' });
  }

  const webhookSecret = Deno.env.get('PUSH_WEBHOOK_SECRET');
  if (!webhookSecret || request.headers.get('x-push-webhook-secret') !== webhookSecret) {
    return jsonResponse(401, { error: 'unauthorized' });
  }

  let payload: WebhookPayload;
  try {
    payload = await request.json();
  } catch {
    return jsonResponse(400, { error: 'invalid_json' });
  }

  const notification = payload?.record;
  if (
    payload?.type !== 'INSERT' ||
    payload?.table !== 'notifications' ||
    payload?.schema !== 'public' ||
    !notification?.student_id ||
    notification.opportunity_id == null
  ) {
    return jsonResponse(400, { error: 'invalid_notification_record' });
  }

  const supabaseUrl = Deno.env.get('SUPABASE_URL');
  const serviceRoleKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');
  const serviceAccountJson = Deno.env.get('FIREBASE_SERVICE_ACCOUNT_JSON');
  if (!supabaseUrl || !serviceRoleKey || !serviceAccountJson) {
    return jsonResponse(500, { error: 'push_service_not_configured' });
  }

  let serviceAccount: FirebaseServiceAccount;
  try {
    serviceAccount = JSON.parse(serviceAccountJson);
  } catch {
    return jsonResponse(500, { error: 'invalid_firebase_service_account' });
  }

  const supabase = createClient(supabaseUrl, serviceRoleKey, {
    auth: { autoRefreshToken: false, persistSession: false },
  });

  const [{ data: devices, error: tokenError }, { data: opportunity, error: opportunityError }] =
    await Promise.all([
      supabase
        .from('student_push_tokens')
        .select('fcm_token')
        .eq('student_id', notification.student_id),
      supabase
        .from('opportunities')
        .select('title')
        .eq('opportunity_id', notification.opportunity_id)
        .maybeSingle(),
    ]);

  if (tokenError || opportunityError) {
    return jsonResponse(500, { error: 'notification_lookup_failed' });
  }
  if (!devices?.length) {
    return jsonResponse(200, { sent: 0, reason: 'no_registered_devices' });
  }

  const jwtClient = new JWT({
    email: serviceAccount.client_email,
    key: serviceAccount.private_key,
    scopes: ['https://www.googleapis.com/auth/firebase.messaging'],
  });

  let accessToken: string;
  try {
    const tokenResult = await jwtClient.authorize();
    if (!tokenResult.access_token) throw new Error('missing_access_token');
    accessToken = tokenResult.access_token;
  } catch {
    return jsonResponse(502, { error: 'firebase_authorization_failed' });
  }

  const title = opportunity?.title?.toString() ?? 'New campus opportunity';
  const body = opportunity?.title
    ? `${opportunity.title} is now available.`
    : 'A new opportunity is now available.';
  let sent = 0;
  let failed = 0;

  for (const device of devices) {
    try {
      const response = await fetch(
        `https://fcm.googleapis.com/v1/projects/${serviceAccount.project_id}/messages:send`,
        {
          method: 'POST',
          headers: {
            Authorization: `Bearer ${accessToken}`,
            'Content-Type': 'application/json',
          },
          body: JSON.stringify({
            message: {
              token: device.fcm_token,
              notification: { title, body },
              data: {
                notification_id: String(notification.notification_id),
                opportunity_id: String(notification.opportunity_id),
              },
              android: {
                priority: 'high',
                notification: { channel_id: 'campus_opportunities' },
              },
              apns: { payload: { aps: { sound: 'default' } } },
            },
          }),
        },
      );

      if (response.ok) {
        sent += 1;
      } else {
        failed += 1;
      }
    } catch {
      failed += 1;
    }
  }

  return jsonResponse(200, { sent, failed });
});
