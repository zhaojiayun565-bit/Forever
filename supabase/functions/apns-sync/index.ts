import { serve } from "https://deno.land/std@0.168.0/http/server.ts"
import { createClient } from "https://esm.sh/@supabase/supabase-js@2.38.4"
import { create } from "https://deno.land/x/djwt@v2.9.1/mod.ts"

const supabaseUrl = Deno.env.get("SUPABASE_URL")!
const supabaseServiceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!
const supabase = createClient(supabaseUrl, supabaseServiceKey)

type AlertType =
  | "note"
  | "drawing_started"
  | "question_reveal"
  | "wallpaper"
  | "streak_reminder"
  | "memory_comment"

type AlertPushEvent = { type: AlertType; title: string; body: string; route: string; questionId?: string }
type LocationPushEvent = { type: "location" }
type PushEvent = AlertPushEvent | LocationPushEvent

type CoupleRow = {
  id: string
  user1_id: string
  user2_id: string
  board_wallpaper_url?: string | null
  board_wallpaper_updated_by?: string | null
}

type CoupleAnswerRow = {
  id: string
  couple_id: string
  question_id: string
  partner_a_id: string
  partner_a_response?: string | null
  partner_b_id: string
  partner_b_response?: string | null
  partner_a_answered_at?: string | null
  partner_b_answered_at?: string | null
}

type QuestionRow = {
  question_text: string
  is_daily: boolean
  question_categories?: { title?: string | null } | null
}

type MemoryCommentRow = {
  id: string
  memory_id: string
  author_id: string
  body: string
}

type ProfileRow = {
  id: string
  display_name?: string | null
  device_token?: string | null
  apns_environment?: ApnsEnvironment | null
  latitude?: number | null
  longitude?: number | null
  location_updated_at?: string | null
  latest_note_url?: string | null
  latest_message?: string | null
  drawing_started_at?: string | null
}

type ApnsEnvironment = "development" | "production"

/** A device to push to; the environment picks the APNs host its token was issued for. */
type PushTarget = { userId: string; token: string; environment: ApnsEnvironment | null }

type DirectPushPayload = {
  mode: "direct"
  recipient_id: string
  title: string
  body: string
  type: AlertType
  route: string
  question_id?: string
}

/** True when the user moved, or re-reported their location (heartbeat that refreshes "updated" time). */
function locationChanged(record: Record<string, unknown>, oldRecord: Record<string, unknown>): boolean {
  const lat = record.latitude as number | null | undefined
  const lon = record.longitude as number | null | undefined
  if (lat == null || lon == null) return false
  if (record.location_updated_at != null && record.location_updated_at !== oldRecord.location_updated_at) return true
  const oldLat = oldRecord.latitude as number | null | undefined
  const oldLon = oldRecord.longitude as number | null | undefined
  if (oldLat == null || oldLon == null) return true
  const threshold = 0.0005
  return Math.abs(lat - oldLat) > threshold || Math.abs(lon - oldLon) > threshold
}

function distanceMiles(lat1: number, lon1: number, lat2: number, lon2: number): number {
  const toRad = (deg: number) => (deg * Math.PI) / 180
  const earthRadiusMeters = 6_371_000
  const dLat = toRad(lat2 - lat1)
  const dLon = toRad(lon2 - lon1)
  const a =
    Math.sin(dLat / 2) ** 2 +
    Math.cos(toRad(lat1)) * Math.cos(toRad(lat2)) * Math.sin(dLon / 2) ** 2
  const meters = earthRadiusMeters * 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a))
  return meters / 1609.344
}

let cachedJwt: { token: string; expiresAt: number } | null = null

async function getApnsJwt(): Promise<string> {
  const now = Math.floor(Date.now() / 1000)
  if (cachedJwt && cachedJwt.expiresAt > now + 60) return cachedJwt.token
  const teamId = Deno.env.get("APPLE_TEAM_ID")!
  const keyId = Deno.env.get("APPLE_KEY_ID")!
  const privateKeyStr = Deno.env.get("APPLE_P8_KEY")!
  const pemContents = privateKeyStr
    .replace("-----BEGIN PRIVATE KEY-----", "")
    .replace("-----END PRIVATE KEY-----", "")
    .replace(/\s/g, "")
  const binaryDerString = atob(pemContents)
  const binaryDer = new Uint8Array([...binaryDerString].map((char) => char.charCodeAt(0)))
  const key = await crypto.subtle.importKey(
    "pkcs8", binaryDer.buffer, { name: "ECDSA", namedCurve: "P-256" }, false, ["sign"]
  )
  const token = await create({ alg: "ES256", kid: keyId }, { iss: teamId, iat: now }, key)
  cachedJwt = { token, expiresAt: now + 3000 }
  return token
}

/** Sandbox for Xcode-installed builds, production for TestFlight / App Store; env var covers legacy tokens. */
function apnsHost(environment: ApnsEnvironment | null): string {
  if (environment === "development") return "api.sandbox.push.apple.com"
  if (environment === "production") return "api.push.apple.com"
  return Deno.env.get("APPLE_APNS_HOST") ?? "api.sandbox.push.apple.com"
}

async function sendApns(
  target: PushTarget,
  pushBody: Record<string, unknown>,
  pushType: "alert" | "background"
): Promise<Response> {
  const bundleId = Deno.env.get("APPLE_BUNDLE_ID")!
  const jwt = await getApnsJwt()
  const pushResponse = await fetch(`https://${apnsHost(target.environment)}/3/device/${target.token}`, {
    method: "POST",
    headers: {
      authorization: `bearer ${jwt}`,
      "apns-topic": bundleId,
      "apns-push-type": pushType,
      "apns-priority": pushType === "alert" ? "10" : "5",
    },
    body: JSON.stringify(pushBody),
  })
  if (!pushResponse.ok) {
    const errText = await pushResponse.text()
    console.error("APNs Error:", errText)
    if (pushResponse.status === 410 || errText.includes("BadDeviceToken")) {
      // Token is dead (app deleted) or belongs to the other APNs environment; stop pushing to it.
      await supabase.from("profiles")
        .update({ device_token: null, apns_environment: null })
        .eq("id", target.userId).eq("device_token", target.token)
    }
    return new Response(`APNs error: ${errText}`, { status: 500 })
  }
  return new Response(JSON.stringify({ success: true }), { status: 200 })
}

async function fetchPushTarget(userId: string): Promise<PushTarget | null> {
  const { data, error } = await supabase.from("profiles")
    .select("device_token, apns_environment").eq("id", userId).single()
  if (error || !data?.device_token) return null
  return { userId, token: data.device_token, environment: data.apns_environment ?? null }
}

/** How the recipient names their partner right now: their own nickname from Settings, else the partner's display name. */
async function partnerNameFor(recipientId: string, partnerId: string): Promise<string> {
  const [{ data: recipient }, { data: partner }] = await Promise.all([
    supabase.from("profiles").select("partner_nickname").eq("id", recipientId).maybeSingle(),
    supabase.from("profiles").select("display_name").eq("id", partnerId).maybeSingle(),
  ])
  return recipient?.partner_nickname?.trim() || partner?.display_name?.trim() || "Your partner"
}

async function sendAlertToRecipient(
  recipientId: string,
  event: AlertPushEvent,
  extras: Record<string, unknown> = {}
): Promise<Response> {
  const target = await fetchPushTarget(recipientId)
  if (!target) return new Response("No device token.", { status: 200 })
  const pushBody: Record<string, unknown> = {
    aps: { alert: { title: event.title, body: event.body }, sound: "default", "content-available": 1 },
    type: event.type,
    route: event.route,
    ...extras,
  }
  if (event.questionId) pushBody.question_id = event.questionId
  return await sendApns(target, pushBody, "alert")
}

async function handleProfilesWebhook(record: ProfileRow, oldRecord: Record<string, unknown>): Promise<Response> {
  let buildAlert: ((senderName: string) => AlertPushEvent) | null = null
  let isLocation = false
  if (record.latest_note_url && record.latest_note_url !== oldRecord.latest_note_url) {
    buildAlert = (name) => ({ type: "note", title: "New Drawing", body: `${name} sent you a drawing!`, route: "drawingboard" })
  } else if (record.drawing_started_at && record.drawing_started_at !== oldRecord.drawing_started_at) {
    buildAlert = (name) => ({ type: "drawing_started", title: `${name} is drawing`, body: "Tap to join them on the board", route: "drawingboard" })
  } else if (record.latest_message && record.latest_message !== oldRecord.latest_message) {
    const message = record.latest_message
    buildAlert = (name) => ({ type: "note", title: name, body: message, route: "home" })
  } else if (locationChanged(record as unknown as Record<string, unknown>, oldRecord)) {
    isLocation = true
  }
  if (!buildAlert && !isLocation) return new Response("No syncable change, ignoring.", { status: 200 })

  const { data: couple, error: coupleError } = await supabase
    .from("couples").select("*")
    .or(`user1_id.eq.${record.id},user2_id.eq.${record.id}`)
    .order("created_at", { ascending: true }).limit(1).single()
  if (coupleError || !couple) throw new Error("Couple not found")

  const partnerId = couple.user1_id === record.id ? couple.user2_id : couple.user1_id
  const { data: partner, error: partnerError } = await supabase
    .from("profiles").select("device_token, apns_environment, latitude, longitude, partner_nickname").eq("id", partnerId).single()
  if (partnerError || !partner?.device_token) return new Response("No device token.", { status: 200 })
  const target: PushTarget = { userId: partnerId, token: partner.device_token, environment: partner.apns_environment ?? null }

  if (isLocation || !buildAlert) {
    let partnerDistance: number | null = null
    if (partner.latitude != null && partner.longitude != null && record.latitude != null && record.longitude != null) {
      partnerDistance = distanceMiles(partner.latitude, partner.longitude, record.latitude, record.longitude)
    }
    return await sendApns(target, {
      aps: { "content-available": 1 },
      type: "location",
      partner_latitude: record.latitude,
      partner_longitude: record.longitude,
      partner_distance: partnerDistance,
      partner_location_updated_at: record.location_updated_at ?? null,
    }, "background")
  }

  // The recipient's nickname for the sender, read at send time; the sender's own name is only a fallback.
  const senderName = partner.partner_nickname?.trim() || record.display_name?.trim() || "Your partner"
  const event = buildAlert(senderName)
  return await sendApns(target, {
    aps: { alert: { title: event.title, body: event.body }, sound: "default", "content-available": 1 },
    type: event.type,
    route: event.route,
    note_url: record.latest_note_url,
    latest_message: record.latest_message,
  }, "alert")
}

/** Shortens a question for notification copy. */
function questionSnippet(text: string): string {
  const trimmed = text.trim()
  return trimmed.length > 90 ? `${trimmed.slice(0, 89)}…` : trimmed
}

/** Partner just answered a question (any topic): tell the other partner, or announce the reveal if both are in. */
async function handleCoupleAnswersWebhook(record: CoupleAnswerRow, oldRecord: Partial<CoupleAnswerRow>): Promise<Response> {
  const aNew = record.partner_a_answered_at != null && oldRecord.partner_a_answered_at == null
  const bNew = record.partner_b_answered_at != null && oldRecord.partner_b_answered_at == null
  if (aNew === bNew) return new Response("No single new answer, ignoring.", { status: 200 })

  const actorId = aNew ? record.partner_a_id : record.partner_b_id
  const recipientId = aNew ? record.partner_b_id : record.partner_a_id
  const isReveal = record.partner_a_answered_at != null && record.partner_b_answered_at != null

  const { data: question, error: questionError } = await supabase
    .from("questions").select("question_text, is_daily, question_categories(title)")
    .eq("id", record.question_id).single()
  if (questionError || !question) return new Response("Question not found, ignoring.", { status: 200 })
  const questionRow = question as QuestionRow

  const senderName = await partnerNameFor(recipientId, actorId)
  let event: AlertPushEvent
  if (questionRow.is_daily) {
    event = {
      type: "question_reveal",
      title: "Daily Question",
      body: isReveal
        ? `${senderName} answered today's question too! 💞 Tap to see both answers.`
        : `${senderName} just answered today's question! 👀 Answer yours to unlock what they said.`,
      route: "home",
      questionId: record.question_id,
    }
  } else {
    const snippet = questionSnippet(questionRow.question_text)
    event = {
      type: "question_reveal",
      title: questionRow.question_categories?.title?.trim() || "Questions",
      body: isReveal
        ? `${senderName} answered “${snippet}” too! 💞 Tap to see both answers.`
        : `${senderName} answered “${snippet}” 👀 Answer yours to unlock what they said.`,
      route: "questions",
      questionId: record.question_id,
    }
  }
  return await sendAlertToRecipient(recipientId, event)
}

async function handleCouplesWebhook(record: CoupleRow, oldRecord: CoupleRow): Promise<Response> {
  if (record.board_wallpaper_url === oldRecord.board_wallpaper_url) {
    return new Response("Wallpaper unchanged, ignoring.", { status: 200 })
  }
  if (!record.board_wallpaper_updated_by) return new Response("No wallpaper actor, ignoring.", { status: 200 })

  const actorId = record.board_wallpaper_updated_by
  const recipientId = record.user1_id === actorId ? record.user2_id : record.user1_id
  const senderName = await partnerNameFor(recipientId, actorId)

  return await sendAlertToRecipient(recipientId, {
    type: "wallpaper",
    title: "Drawing Board",
    body: `🎨 ${senderName} just changed your board's wallpaper. Open it to check it out!`,
    route: "drawingboard",
  })
}

/** Pushes a new memory comment to the author's partner, naming the author the way the partner sees them. */
async function handleMemoryCommentsWebhook(record: MemoryCommentRow): Promise<Response> {
  const { data: memory, error: memoryError } = await supabase
    .from("memories").select("couple_id").eq("id", record.memory_id).single()
  if (memoryError || !memory?.couple_id) return new Response("Memory not shared, ignoring.", { status: 200 })

  const { data: couple, error: coupleError } = await supabase
    .from("couples").select("user1_id, user2_id").eq("id", memory.couple_id).single()
  if (coupleError || !couple) throw new Error("Couple not found")

  const recipientId = couple.user1_id === record.author_id ? couple.user2_id : couple.user1_id
  if (!recipientId || recipientId === record.author_id) return new Response("No partner, ignoring.", { status: 200 })

  const senderName = await partnerNameFor(recipientId, record.author_id)
  const text = record.body.trim()
  const preview = text.length > 180 ? `${text.slice(0, 179)}…` : text

  return await sendAlertToRecipient(recipientId, {
    type: "memory_comment",
    title: `${senderName} commented on a memory`,
    body: preview,
    route: "memory",
  }, { memory_id: record.memory_id })
}

async function handleDirectPush(payload: DirectPushPayload): Promise<Response> {
  return await sendAlertToRecipient(payload.recipient_id, {
    type: payload.type,
    title: payload.title,
    body: payload.body,
    route: payload.route,
    questionId: payload.question_id,
  }, payload.question_id ? { question_id: payload.question_id } : {})
}

/** True when the caller's JWT has the service_role claim (database triggers via Vault, cron). */
function isServiceRoleRequest(req: Request): boolean {
  // Signature is already verified by the gateway (verify_jwt = true in config.toml); only the claim is read here.
  const token = (req.headers.get("Authorization") ?? "").replace(/^Bearer\s+/i, "")
  const payloadSegment = token.split(".")[1]
  if (!payloadSegment) return false
  try {
    const claims = JSON.parse(atob(payloadSegment.replace(/-/g, "+").replace(/_/g, "/")))
    return claims.role === "service_role"
  } catch {
    return false
  }
}

serve(async (req) => {
  if (!isServiceRoleRequest(req)) return new Response("Forbidden", { status: 403 })
  try {
    const payload = await req.json()
    if (payload.mode === "direct") return await handleDirectPush(payload as DirectPushPayload)

    const table = payload.table as string | undefined
    if (table === "profiles") return await handleProfilesWebhook(payload.record as ProfileRow, payload.old_record ?? {})
    if (table === "couple_answers") {
      return await handleCoupleAnswersWebhook(payload.record as CoupleAnswerRow, (payload.old_record ?? {}) as Partial<CoupleAnswerRow>)
    }
    if (table === "couples") return await handleCouplesWebhook(payload.record as CoupleRow, (payload.old_record ?? {}) as CoupleRow)
    if (table === "memory_comments") return await handleMemoryCommentsWebhook(payload.record as MemoryCommentRow)

    if (payload.record?.id) {
      return await handleProfilesWebhook(payload.record as ProfileRow, payload.old_record ?? {})
    }
    return new Response("Unknown payload, ignoring.", { status: 200 })
  } catch (error) {
    const message = error instanceof Error ? error.message : String(error)
    return new Response(JSON.stringify({ error: message }), { status: 400 })
  }
})
