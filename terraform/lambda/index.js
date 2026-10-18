
'use strict';

const { SNSClient, PublishCommand } = require('@aws-sdk/client-sns');

const sns = new SNSClient({});

exports.handler = async (event) => {
  console.log('Received CloudWatch Alarm Event:', JSON.stringify(event, null, 2));

  const alarmName = event?.detail?.alarmName || 'UnknownAlarm';
  const alarmDescription =
    event?.detail?.alarmDescription || 'No description provided';
  const state = event?.detail?.state?.value || 'UNKNOWN';
  const reason = event?.detail?.state?.reason || 'No reason supplied';

  const message = `
Alarm Name: ${alarmName}
State: ${state}
Description:
${alarmDescription}
Reason:
${reason}
`.trim();

  const params = {
    Message: message,
    Subject: `[ALERT] ${alarmName} (${state})`,
    TopicArn: process.env.SNS_TOPIC_ARN
  };

  await sns.send(new PublishCommand(params));

  console.log('Published alert to SNS topic', params.TopicArn);

  return {
    statusCode: 200,
    body: JSON.stringify({ status: 'Alert sent' })
  };
};










































// 'use strict';

// const AWS = require('aws-sdk');
// const sns = new AWS.SNS();

// exports.handler = async (event) => {
//   console.log('Received CloudWatch Alarm Event:', JSON.stringify(event, null, 2));

//   const alarmName = event?.detail?.alarmName || 'UnknownAlarm';
//   const alarmDescription = event?.detail?.alarmDescription || 'No description provided';
//   const state = event?.detail?.state?.value || 'UNKNOWN';
//   const reason = event?.detail?.state?.reason || 'No reason supplied';

//   const message = `
// Alarm Name: ${alarmName}
// State: ${state}

// Description:
// ${alarmDescription}

// Reason:
// ${reason}
// `.trim();

//   const params = {
//     Message: message,
//     Subject: `[ALERT] ${alarmName} (${state})`,
//     TopicArn: process.env.SNS_TOPIC_ARN
//   };

//   await sns.publish(params).promise();

//   console.log('Published alert to SNS topic', params.TopicArn);

//   return {
//     statusCode: 200,
//     body: JSON.stringify({ status: 'Alert sent' })
//   };
// };



