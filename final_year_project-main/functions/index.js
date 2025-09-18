const {onDocumentCreated} = require('firebase-functions/v2/firestore');
const {initializeApp} = require('firebase-admin/app');
const {getFirestore} = require('firebase-admin/firestore');
const {getMessaging} = require('firebase-admin/messaging');

initializeApp();

exports.notify = onDocumentCreated('assignments/{id}', async (event) => {
  const data = event.data.data();
  console.log('New assignment:', data);

  // Validate assignment data
  const studentSapId = data.studentSapId;
  const title = data.title || 'New Assignment';
  if (!studentSapId) {
    console.error('No studentSapId found in assignment:', data);
    return;
  }

  const tokens = [];

  try {
    const db = getFirestore();
    const messaging = getMessaging();

    // Fetch student token
    const studentQuery = await db
        .collection('students')
        .where('sapId', '==', studentSapId)
        .limit(1)
        .get();

    if (!studentQuery.empty) {
      const studentData = studentQuery.docs[0].data();
      const studentToken = studentData.fcmToken;
      if (studentToken) {
        tokens.push(studentToken);
        console.log(`Student token added for sapId: ${studentSapId}`);
      }
    } else {
      console.log(`No student found for sapId: ${studentSapId}`);
    }

    // Fetch parent token (linked via stuSapId)
    const parentQuery = await db
        .collection('parents')
        .where('stuSapId', '==', studentSapId)
        .limit(1)
        .get();

    if (!parentQuery.empty) {
      const parentData = parentQuery.docs[0].data();
      const parentToken = parentData.fcmToken;
      if (parentToken) {
        tokens.push(parentToken);
        console.log(`Parent token added for stuSapId: ${studentSapId}`);
      }
    } else {
      console.log(`No parent found for stuSapId: ${studentSapId}`);
    }

    // Send notifications if tokens are available
    if (tokens.length > 0) {
      const message = {
        tokens,
        notification: {
          title: '📘 New Assignment Added!',
          body: `${title} is now available. Check the app for details.`,
        },
        data: {
          assignmentId: event.params.id,
          studentSapId,
        },
      };

      const response = await messaging.sendMulticast(message);
      console.log(
          `Successfully sent notifications: ${response.successCount} ` +
        `succeeded, ${response.failureCount} failed`,
      );

      // Log failures for debugging
      response.responses.forEach((resp, index) => {
        if (!resp.success) {
          console.error(
              `Failed to send to token ${tokens[index]}: ` +
            `${resp.error.message}`,
          );
        }
      });
    } else {
      console.log('No valid tokens found to send notifications.');
    }
  } catch (error) {
    console.error('Error processing notification:', error);
  }
});
