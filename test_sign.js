const { signRequest } = require('./volc_sign');

const ak = '';
const sk = '';

const headers = {
  'Host': 'visual.volcengineapi.com',
  'Content-Type': 'application/json',
  'X-Date': ''
};

const body = JSON.stringify({
  req_key: 'jimeng_t2i_v30',
  prompt: 'test',
  return_url: true
});

const signed = signRequest(ak, sk, 'POST', '/', 'Action=CVSync2AsyncSubmitTask&Version=2022-08-31', headers, body);

console.log('Signed headers:');
console.log(signed);

// 测试请求
const https = require('https');

const options = {
  hostname: 'visual.volcengineapi.com',
  port: 443,
  path: '/?Action=CVSync2AsyncSubmitTask&Version=2022-08-31',
  method: 'POST',
  headers: {
    ...headers,
    ...signed
  },
  timeout: 30000
};

const req = https.request(options, (res) => {
  let data = [];
  res.on('data', (chunk) => data.push(chunk));
  res.on('end', () => {
    const body = Buffer.concat(data).toString();
    console.log('\nResponse status:', res.statusCode);
    console.log('Response body:', body.substring(0, 1000));
  });
});

req.on('error', (e) => {
  console.error('Request error:', e.message);
});

req.on('timeout', () => {
  console.error('Request timeout');
  req.destroy();
});

req.write(body);
req.end();
