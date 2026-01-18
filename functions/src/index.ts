import * as admin from "firebase-admin";
import * as nodemailer from "nodemailer";
import {onDocumentUpdated} from "firebase-functions/v2/firestore";
import * as logger from "firebase-functions/logger";

admin.initializeApp();

// TODO: replace this with your real SMTP settings
const transporter = nodemailer.createTransport({
  host: "smtp.yourprovider.com",
  port: 587,
  secure: false,
  auth: {
    user: "YOUR_SMTP_USER",
    pass: "YOUR_SMTP_PASSWORD",
  },
});

export const onUserStatusChange = onDocumentUpdated("users/{uid}", async (event) => {
  const before = event.data?.before.data() as any | undefined;
  const after = event.data?.after.data() as any | undefined;

  if (!before || !after) {
    logger.warn("Missing before/after snapshot", {params: event.params});
    return;
  }

  const prevStatus = before.status;
  const newStatus = after.status;

  // Ignore if status didn't actually change
  if (prevStatus === newStatus) return;

  const email = after.email as string | undefined;
  if (!email) {
    logger.warn("User has no email, skipping", {uid: event.params.uid});
    return;
  }

  const firstName = (after.firstName as string | undefined) ?? "there";
  const rejectionReason = after.rejectionReason as string | undefined;

  let subject: string;
  let text: string;

  if (newStatus === "approved") {
    subject = "Your VAWC account has been approved";
    text = `Hi ${firstName},

Your account application has been approved. You can now use all features in the app.

Thank you,
VAWC Admin`;
  } else if (newStatus === "rejected") {
    subject = "Your VAWC account application was rejected";
    text = `Hi ${firstName},

Unfortunately, your account application was rejected.

Reason:
${rejectionReason ?? "Not specified."}

You may update your details in the app and re-submit.

Thank you,
VAWC Admin`;
  } else {
    // Only handle approved/rejected
    return;
  }

  try {
    await transporter.sendMail({
      from: '"VAWC Admin" <no-reply@yourdomain.com>',
      to: email,
      subject,
      text,
    });
    logger.info("Status email sent", {
      uid: event.params.uid,
      email,
      newStatus,
    });
  } catch (err) {
    logger.error("Failed to send email", err as any);
  }
});
