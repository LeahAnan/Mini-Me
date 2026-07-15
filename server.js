const http = require('http');
const https = require('https');
const fs = require('fs');
const pathModule = require('path');
const { execSync } = require('child_process');

let signRequest, buildText2ImageRequest, buildImage2ImageRequest;
try {
  const volcSign = require('./volc_sign');
  signRequest = volcSign.signRequest;
  buildText2ImageRequest = volcSign.buildText2ImageRequest;
  buildImage2ImageRequest = volcSign.buildImage2ImageRequest;
} catch (e) {
  console.log('Warning: volc_sign.js not found, using mock functions');
  signRequest = () => ({ 'X-Date': '', 'Authorization': '', 'X-Content-Sha256': '' });
  buildText2ImageRequest = (prompt) => ({ req_key: 'jimeng_t2i_v30', prompt });
  buildImage2ImageRequest = (prompt, imageBase64) => ({ req_key: 'jimeng_i2i_v30', prompt, image_base64: imageBase64 });
}

// 捕获未处理的错误
process.on('uncaughtException', (err) => {
  console.error('Uncaught Exception:', err);
});

process.on('unhandledRejection', (reason, promise) => {
  console.error('Unhandled Rejection at:', promise, 'reason:', reason);
});

const PORT = parseInt(process.env.SERVER_PORT || '8002', 10);

// 火山引擎API配置
const VOLC_API_HOST = 'visual.volcengineapi.com';
const VOLC_API_PATH = '/';

// 从环境变量获取AK/SK，如果没有则使用请求中传入的
function getCredentials(req) {
  const headerAk = req.headers['x-volc-access-key'];
  const headerSk = req.headers['x-volc-secret-key'];

  if (headerAk && headerSk) {
    return { accessKeyId: headerAk, secretAccessKey: headerSk };
  }

  if (process.env.VOLC_ACCESS_KEY && process.env.VOLC_SECRET_KEY) {
    return {
      accessKeyId: process.env.VOLC_ACCESS_KEY,
      secretAccessKey: process.env.VOLC_SECRET_KEY
    };
  }

  return null;
}

/**
 * 使用curl调用火山引擎API（绕过Node.js TLS问题）
 */
function callVolcAPI(credentials, requestBody, action) {
  return new Promise((resolve, reject) => {
    const queryString = `Action=${action}&Version=2022-08-31`;
    const body = JSON.stringify(requestBody);

    const headers = {
      'Host': VOLC_API_HOST,
      'Content-Type': 'application/json',
      'X-Date': ''
    };

    const signedHeaders = signRequest(
      credentials.accessKeyId,
      credentials.secretAccessKey,
      'POST',
      VOLC_API_PATH,
      queryString,
      headers,
      body
    );

    // 构建curl命令
    const url = `https://${VOLC_API_HOST}${VOLC_API_PATH}?${queryString}`;
    const curlCmd = [
      'curl', '-s', '--max-time', '30',
      '-X', 'POST',
      `"${url}"`,
      '-H', `"Content-Type: application/json"`,
      '-H', `"Host: ${VOLC_API_HOST}"`,
      '-H', `"X-Date: ${signedHeaders['X-Date']}"`,
      '-H', `"Authorization: ${signedHeaders['Authorization']}"`,
      '-H', `"X-Content-Sha256: ${signedHeaders['X-Content-Sha256']}"`,
      '-d', `'${body.replace(/'/g, "'\\''")}'`
    ].join(' ');

    console.log('Calling Volcengine via curl...');

    const { exec } = require('child_process');
    exec(curlCmd, { timeout: 35000, maxBuffer: 10 * 1024 * 1024 }, (err, stdout, stderr) => {
      if (err) {
        console.error('curl error:', err.message);
        reject(new Error('curl failed: ' + err.message));
        return;
      }
      try {
        console.log('Response:', stdout.substring(0, 500));
        resolve(JSON.parse(stdout));
      } catch (e) {
        reject(new Error('Invalid response: ' + stdout.substring(0, 200)));
      }
    });
  });
}

const server = http.createServer((req, res) => {
  console.log(`[${new Date().toISOString()}] ${req.method} ${req.url}`);

  const url = new URL(req.url, `http://localhost:${PORT}`);
  const path = url.pathname;

  res.setHeader('Access-Control-Allow-Origin', '*');
  res.setHeader('Access-Control-Allow-Methods', 'GET, POST, OPTIONS');
  res.setHeader('Access-Control-Allow-Headers', 'Content-Type, Authorization, X-Volc-Access-Key, X-Volc-Secret-Key');

  if (req.method === 'OPTIONS') {
    res.writeHead(200);
    res.end();
    return;
  }

  if (path === '/health') {
    res.writeHead(200, { 'Content-Type': 'application/json' });
    res.end(JSON.stringify({ status: 'ok', service: 'volcengine-jimeng-proxy' }));
    return;
  }

  if (path === '/text2image/generation') {
    handleText2Image(req, res);
    return;
  }

  if (path === '/image2image/generation') {
    handleImage2Image(req, res);
    return;
  }

  // 静态文件服务（Flutter Web应用）
  return serveStaticFile(req, res, path);
});

/**
 * 提供Flutter Web静态文件服务
 */
function serveStaticFile(req, res, requestPath) {
  const webRoot = pathModule.join(__dirname, 'build', 'web');

  // 规范化路径
  let filePath = requestPath;
  if (filePath === '/' || filePath === '') {
    filePath = '/index.html';
  }

  const fullPath = pathModule.join(webRoot, filePath);

  // 安全检查：防止路径遍历
  if (!fullPath.startsWith(webRoot)) {
    console.log(`[STATIC] 403 Forbidden: ${requestPath}`);
    res.writeHead(403, { 'Content-Type': 'text/plain' });
    res.end('Forbidden');
    return;
  }

  // 根据扩展名设置Content-Type
  const ext = pathModule.extname(fullPath).toLowerCase();
  const contentTypes = {
    '.html': 'text/html; charset=utf-8',
    '.js': 'application/javascript; charset=utf-8',
    '.css': 'text/css; charset=utf-8',
    '.json': 'application/json; charset=utf-8',
    '.png': 'image/png',
    '.jpg': 'image/jpeg',
    '.jpeg': 'image/jpeg',
    '.gif': 'image/gif',
    '.svg': 'image/svg+xml',
    '.ico': 'image/x-icon',
    '.woff': 'font/woff',
    '.woff2': 'font/woff2',
    '.ttf': 'font/ttf',
    '.otf': 'font/otf',
    '.wasm': 'application/wasm',
  };

  fs.readFile(fullPath, (err, data) => {
    if (err) {
      // 如果是API路径或资源路径，返回404而不是index.html
      if (filePath.startsWith('/assets/') || filePath.startsWith('/flutter') || filePath.endsWith('.json')) {
        console.log(`[STATIC] 404 Not Found: ${requestPath} (asset)`);
        res.writeHead(404, { 'Content-Type': 'text/plain' });
        res.end('Not found');
        return;
      }
      
      // 对于其他路径，返回index.html（SPA路由）
      console.log(`[STATIC] 200 SPA fallback: ${requestPath} -> index.html`);
      fs.readFile(pathModule.join(webRoot, 'index.html'), (err2, indexData) => {
        if (err2) {
          res.writeHead(404, { 'Content-Type': 'text/plain' });
          res.end('Not found');
          return;
        }
        res.writeHead(200, { 'Content-Type': 'text/html; charset=utf-8' });
        res.end(indexData);
      });
      return;
    }

    // 文件存在，读取并返回
    console.log(`[STATIC] 200 OK: ${requestPath} (${ext || 'unknown'}, ${data.length} bytes)`);
    
    const contentType = contentTypes[ext] || 'application/octet-stream';
    res.writeHead(200, {
      'Content-Type': contentType,
      'Content-Length': data.length,
      'Cache-Control': 'public, max-age=31536000'
    });
    res.end(data);
  });
}

async function handleText2Image(req, res) {
  let body = [];
  req.on('data', (chunk) => body.push(chunk));
  req.on('end', async () => {
    try {
      const requestBody = JSON.parse(Buffer.concat(body).toString());
      const credentials = getCredentials(req);

      if (!credentials) {
        res.writeHead(401, { 'Content-Type': 'application/json' });
        res.end(JSON.stringify({
          success: false,
          message: 'Missing Volcengine credentials.'
        }));
        return;
      }

      console.log('Text2Image prompt:', requestBody.prompt?.substring(0, 100) + '...');

      const volcRequestBody = buildText2ImageRequest(requestBody.prompt, {
        negativePrompt: requestBody.negative_prompt,
        width: requestBody.width,
        height: requestBody.height,
        seed: requestBody.seed,
        usePreLlm: requestBody.use_pre_llm
      });

      // 提交任务
      const result = await callVolcAPI(credentials, volcRequestBody, 'CVSync2AsyncSubmitTask');

      if (result.ResponseMetadata?.Error) {
        res.writeHead(200, { 'Content-Type': 'application/json' });
        res.end(JSON.stringify({
          success: false,
          message: result.ResponseMetadata.Error.Message || 'Task submission failed',
          code: result.ResponseMetadata.Error.Code
        }));
        return;
      }

      const taskId = result.data?.task_id;
      if (!taskId) {
        res.writeHead(200, { 'Content-Type': 'application/json' });
        res.end(JSON.stringify({
          success: false,
          message: 'No task_id returned',
          raw: JSON.stringify(result).substring(0, 500)
        }));
        return;
      }

      console.log('Task submitted, task_id:', taskId);

      // 轮询查询结果
      const taskResult = await pollTaskResult(credentials, taskId, volcRequestBody.req_key);

      if (taskResult.status === 'success' && (taskResult.imageUrl || taskResult.imageBase64)) {
        if (taskResult.imageBase64) {
          // 直接返回base64数据
          res.writeHead(200, { 'Content-Type': 'application/json' });
          res.end(JSON.stringify({
            success: true,
            data: {
              image_base64: taskResult.imageBase64
            }
          }));
        } else {
          // 从URL下载图片
          const imageData = await downloadImage(taskResult.imageUrl);
          if (imageData) {
            res.writeHead(200, { 'Content-Type': 'application/json' });
            res.end(JSON.stringify({
              success: true,
              data: {
                image_base64: imageData.toString('base64'),
                image_url: taskResult.imageUrl
              }
            }));
          } else {
            res.writeHead(200, { 'Content-Type': 'application/json' });
            res.end(JSON.stringify({
              success: true,
              data: {
                image_url: taskResult.imageUrl
              }
            }));
          }
        }
      } else {
        res.writeHead(200, { 'Content-Type': 'application/json' });
        res.end(JSON.stringify({
          success: false,
          message: taskResult.message || 'Task failed or timeout',
          task_status: taskResult.status
        }));
      }
    } catch (err) {
      console.error('Text2Image error:', err);
      res.writeHead(500, { 'Content-Type': 'application/json' });
      res.end(JSON.stringify({ success: false, message: err.message }));
    }
  });
}

async function handleImage2Image(req, res) {
  let body = [];
  req.on('data', (chunk) => body.push(chunk));
  req.on('end', async () => {
    try {
      const requestBody = JSON.parse(Buffer.concat(body).toString());
      const credentials = getCredentials(req);

      if (!credentials) {
        res.writeHead(401, { 'Content-Type': 'application/json' });
        res.end(JSON.stringify({
          success: false,
          message: 'Missing Volcengine credentials.'
        }));
        return;
      }

      console.log('Image2Image prompt:', requestBody.prompt?.substring(0, 100) + '...');
      console.log('Image2Image has image:', requestBody.image_base64 ? 'Yes' : 'No');

      const volcRequestBody = buildImage2ImageRequest(
        requestBody.prompt,
        requestBody.image_base64,
        {
          negativePrompt: requestBody.negative_prompt,
          width: requestBody.width,
          height: requestBody.height,
          seed: requestBody.seed,
          usePreLlm: requestBody.use_pre_llm
        }
      );

      const result = await callVolcAPI(credentials, volcRequestBody, 'CVSync2AsyncSubmitTask');

      if (result.ResponseMetadata?.Error) {
        res.writeHead(200, { 'Content-Type': 'application/json' });
        res.end(JSON.stringify({
          success: false,
          message: result.ResponseMetadata.Error.Message || 'Task submission failed',
          code: result.ResponseMetadata.Error.Code
        }));
        return;
      }

      const taskId = result.data?.task_id;
      if (!taskId) {
        res.writeHead(200, { 'Content-Type': 'application/json' });
        res.end(JSON.stringify({
          success: false,
          message: 'No task_id returned',
          raw: JSON.stringify(result).substring(0, 500)
        }));
        return;
      }

      console.log('Task submitted, task_id:', taskId);

      const taskResult = await pollTaskResult(credentials, taskId, volcRequestBody.req_key);

      if (taskResult.status === 'success' && (taskResult.imageUrl || taskResult.imageBase64)) {
        if (taskResult.imageBase64) {
          res.writeHead(200, { 'Content-Type': 'application/json' });
          res.end(JSON.stringify({
            success: true,
            data: {
              image_base64: taskResult.imageBase64
            }
          }));
        } else {
          const imageData = await downloadImage(taskResult.imageUrl);
          if (imageData) {
            res.writeHead(200, { 'Content-Type': 'application/json' });
            res.end(JSON.stringify({
              success: true,
              data: {
                image_base64: imageData.toString('base64'),
                image_url: taskResult.imageUrl
              }
            }));
          } else {
            res.writeHead(200, { 'Content-Type': 'application/json' });
            res.end(JSON.stringify({
              success: true,
              data: {
                image_url: taskResult.imageUrl
              }
            }));
          }
        }
      } else {
        res.writeHead(200, { 'Content-Type': 'application/json' });
        res.end(JSON.stringify({
          success: false,
          message: taskResult.message || 'Task failed or timeout',
          task_status: taskResult.status
        }));
      }
    } catch (err) {
      console.error('Image2Image error:', err);
      res.writeHead(500, { 'Content-Type': 'application/json' });
      res.end(JSON.stringify({ success: false, message: err.message }));
    }
  });
}

/**
 * 轮询查询任务结果
 */
function pollTaskResult(credentials, taskId, reqKey) {
  return new Promise((resolve, reject) => {
    const maxAttempts = 60;
    const interval = 2000;
    let attempts = 0;

    function query() {
      attempts++;
      console.log(`Polling task ${taskId}, attempt ${attempts}/${maxAttempts}`);

      const requestBody = JSON.stringify({ task_id: taskId });

      callVolcAPI(credentials, { task_id: taskId, req_key: reqKey }, 'CVSync2AsyncGetResult')
        .then(result => {
          if (result.ResponseMetadata?.Error) {
            resolve({ status: 'error', message: result.ResponseMetadata.Error.Message });
            return;
          }

          const taskStatus = result.data?.status;
          console.log('Poll result code:', result.code, 'status:', taskStatus);

          if (taskStatus === 'done') {
            // 优先从binary_data_base64获取图片
            const binaryData = result.data?.binary_data_base64;
            if (binaryData && Array.isArray(binaryData) && binaryData.length > 0) {
              resolve({ status: 'success', imageBase64: binaryData[0] });
              return;
            }

            // 其次从image_urls获取
            const imageUrl = result.data?.image_urls?.[0] ||
              result.data?.result?.image_urls?.[0] ||
              result.data?.result?.image_url ||
              result.data?.image_urls?.[0];

            if (imageUrl) {
              resolve({ status: 'success', imageUrl: imageUrl });
            } else {
              console.log('Result data:', JSON.stringify(result.data).substring(0, 500));
              resolve({ status: 'error', message: 'No image data in result' });
            }
          } else if (taskStatus === 'failed') {
            resolve({ status: 'error', message: 'Task failed: ' + (result.data?.message || '') });
          } else if (taskStatus === 'running' || taskStatus === 'queued' || taskStatus === 'in_queue') {
            if (attempts >= maxAttempts) {
              resolve({ status: 'timeout', message: 'Polling timeout' });
            } else {
              setTimeout(query, interval);
            }
          } else {
            console.log('Full result:', JSON.stringify(result).substring(0, 500));
            if (attempts >= maxAttempts) {
              resolve({ status: 'error', message: `Unknown status: ${taskStatus}` });
            } else {
              setTimeout(query, interval);
            }
          }
        })
        .catch(err => {
          if (attempts >= maxAttempts) {
            resolve({ status: 'error', message: err.message });
          } else {
            setTimeout(query, interval);
          }
        });
    }

    query();
  });
}

/**
 * 下载图片
 */
function downloadImage(url) {
  return new Promise((resolve, reject) => {
    const client = url.startsWith('https:') ? https : http;

    const req = client.get(url, { timeout: 30000 }, (res) => {
      if (res.statusCode >= 300 && res.statusCode < 400 && res.headers.location) {
        downloadImage(res.headers.location).then(resolve).catch(reject);
        return;
      }

      if (res.statusCode !== 200) {
        resolve(null);
        return;
      }

      let data = [];
      res.on('data', (chunk) => data.push(chunk));
      res.on('end', () => {
        resolve(Buffer.concat(data));
      });
    });

    req.on('error', () => resolve(null));
    req.on('timeout', () => {
      req.destroy();
      resolve(null);
    });
  });
}

server.listen(PORT, '0.0.0.0', () => {
  console.log(`\nVolcengine JimengAI Proxy Server running on http://localhost:${PORT}`);
  console.log('=========================================');
  console.log('API Endpoints:');
  console.log(`  POST http://localhost:${PORT}/text2image/generation`);
  console.log(`  POST http://localhost:${PORT}/image2image/generation`);
  console.log(`  GET  http://localhost:${PORT}/health`);
  console.log('=========================================');
  console.log('Static files served from: build/web');
  console.log('Using curl for API calls (bypassing Node.js TLS issues)');
  console.log('=========================================');
});