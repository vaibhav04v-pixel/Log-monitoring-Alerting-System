require('dotenv').config();
const express = require('express');
const winston = require('winston');

const PORT = process.env.PORT || 3000;
const SERVICE_NAME = process.env.SERVICE_NAME || 'log-writer';

const logger = winston.createLogger({
  level: process.env.LOG_LEVEL || 'info',
  format: winston.format.combine(
    winston.format.timestamp(),
    winston.format.printf(({ level, message, timestamp, ...metadata }) => {
      const meta = Object.keys(metadata).length ? ` ${JSON.stringify(metadata)}` : '';
      return `${timestamp} [${SERVICE_NAME}] ${level.toUpperCase()}: ${message}${meta}`;
    })
  ),
  transports: [new winston.transports.Console()]
});

const app = express();

app.get('/health', (req, res) => {
  logger.info('Health check requested');
  res.status(200).json({ status: 'ok', service: SERVICE_NAME, timestamp: new Date().toISOString() });
});

app.get('/log/info', (req, res) => {
  logger.info('Sample info log generated', { route: '/log/info' });
  res.status(200).json({ message: 'INFO log pushed to CloudWatch (via stdout)' });
});

app.get('/log/error', (req, res) => {
  const errMessage = 'Detected ERROR log from application endpoint';
  logger.error(errMessage, { route: '/log/error' });
  res.status(500).json({ message: 'ERROR log pushed to CloudWatch (via stdout)' });
});

app.listen(PORT, () => {
  logger.info(`Server listening on port ${PORT}`);
});

