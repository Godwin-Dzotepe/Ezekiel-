/**
 * OPTIONAL Cloud Function – sends phone push notifications even when the app
 * is closed. Every document written to `notifications` is pushed:
 *   audience "all"      -> FCM topic "all"
 *   audience "security" -> FCM topic "security" (officers + admins)
 *   audience "user"     -> that user's device token
 *
 * Requires the Firebase Blaze (pay-as-you-go) plan. Without it the app still
 * shows alerts while it is open.
 */
const { onDocumentCreated } = require("firebase-functions/v2/firestore");
const { initializeApp } = require("firebase-admin/app");
const { getFirestore } = require("firebase-admin/firestore");
const { getMessaging } = require("firebase-admin/messaging");

initializeApp();

exports.pushNotification = onDocumentCreated("notifications/{id}", async (event) => {
  const n = event.data?.data();
  if (!n) return;

  const message = {
    notification: { title: n.title || "VVU Campus Safety", body: n.body || "" },
    data: { incidentId: n.incidentId || "", audience: n.audience || "" },
    android: { priority: "high", notification: { channelId: "campus_alerts", sound: "default" } },
    apns: { payload: { aps: { sound: "default" } } },
  };

  if (n.audience === "all") {
    await getMessaging().send({ ...message, topic: "all" });
  } else if (n.audience === "security") {
    await getMessaging().send({ ...message, topic: "security" });
  } else if (n.audience === "user" && n.targetUid) {
    const user = await getFirestore().collection("users").doc(n.targetUid).get();
    const token = user.get("fcmToken");
    if (token) await getMessaging().send({ ...message, token });
  }
});
