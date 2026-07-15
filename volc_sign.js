/**
 * 火山引擎 IAM v4 签名工具
 * 用于即梦AI API调用认证
 */

const crypto = require('crypto');

// 固定值
const SERVICE = 'cv';
const REGION = 'cn-north-1';
const VERSION = '2022-08-31';

/**
 * HMAC-SHA256
 */
function hmacSHA256(key, message) {
  return crypto.createHmac('sha256', key).update(message).digest();
}

/**
 * SHA256哈希
 */
function sha256(message) {
  return crypto.createHash('sha256').update(message).digest('hex');
}

/**
 * 获取规范时间格式
 */
function getDateTime(timestamp) {
  const date = new Date(timestamp);
  const year = date.getUTCFullYear();
  const month = String(date.getUTCMonth() + 1).padStart(2, '0');
  const day = String(date.getUTCDate()).padStart(2, '0');
  const hours = String(date.getUTCHours()).padStart(2, '0');
  const minutes = String(date.getUTCMinutes()).padStart(2, '0');
  const seconds = String(date.getUTCSeconds()).padStart(2, '0');
  return {
    date: `${year}${month}${day}`,
    datetime: `${year}${month}${day}T${hours}${minutes}${seconds}Z`
  };
}

/**
 * 生成火山引擎IAM v4签名
 * @param {string} accessKeyId - Access Key ID
 * @param {string} secretAccessKey - Secret Access Key
 * @param {string} method - HTTP方法 (GET/POST)
 * @param {string} uri - 请求路径
 * @param {string} queryString - 查询字符串
 * @param {object} headers - 请求头
 * @param {string} body - 请求体
 * @returns {object} 包含签名的headers
 */
function signRequest(accessKeyId, secretAccessKey, method, uri, queryString, headers, body) {
  const timestamp = Date.now();
  const { date, datetime } = getDateTime(timestamp);

  // 1. 准备规范headers
  const lowerHeaders = {};
  Object.keys(headers).forEach(key => {
    lowerHeaders[key.toLowerCase()] = headers[key];
  });

  // 必须包含的headers
  const signedHeaders = ['host', 'x-date', 'content-type'];

  // 设置x-date为当前时间（如果传入的为空）
  lowerHeaders['x-date'] = datetime;

  const canonicalHeaders = signedHeaders.map(key => {
    const value = lowerHeaders[key] || '';
    return `${key}:${value.trim()}`;
  }).join('\n') + '\n';

  const signedHeadersStr = signedHeaders.join(';');

  // 2. 计算body哈希
  const payloadHash = sha256(body || '');

  // 3. 构建Canonical Request
  const canonicalRequest = [
    method.toUpperCase(),
    uri,
    queryString || '',
    canonicalHeaders,
    signedHeadersStr,
    payloadHash
  ].join('\n');

  // 4. 构建String to Sign
  const credentialScope = `${date}/${REGION}/${SERVICE}/request`;
  const stringToSign = [
    'HMAC-SHA256',
    datetime,
    credentialScope,
    sha256(canonicalRequest)
  ].join('\n');

  // 5. 计算Signature
  const dateKey = hmacSHA256(secretAccessKey, date);
  const regionKey = hmacSHA256(dateKey, REGION);
  const serviceKey = hmacSHA256(regionKey, SERVICE);
  const signingKey = hmacSHA256(serviceKey, 'request');
  const signature = crypto.createHmac('sha256', signingKey).update(stringToSign).digest('hex');

  // 6. 构建Authorization
  const authorization = `HMAC-SHA256 Credential=${accessKeyId}/${credentialScope}, SignedHeaders=${signedHeadersStr}, Signature=${signature}`;

  return {
    'X-Date': datetime,
    'Authorization': authorization,
    'X-Content-Sha256': payloadHash
  };
}

/**
 * 构建即梦AI文生图请求体
 */
function buildText2ImageRequest(prompt, options = {}) {
  return {
    req_key: options.reqKey || 'jimeng_t2i_v30',
    prompt: prompt,
    use_pre_llm: options.usePreLlm !== false,
    seed: options.seed || -1,
    width: options.width || 1024,
    height: options.height || 1024,
    negative_prompt: options.negativePrompt || '',
    return_url: true,
  };
}

/**
 * 构建即梦AI图生图请求体
 */
function buildImage2ImageRequest(prompt, imageBase64, options = {}) {
  return {
    req_key: options.reqKey || 'jimeng_i2i_v30',
    prompt: prompt,
    use_pre_llm: options.usePreLlm !== false,
    seed: options.seed || -1,
    width: options.width || 1024,
    height: options.height || 1024,
    negative_prompt: options.negativePrompt || '',
    image_base64: imageBase64,
    return_url: true,
  };
}

module.exports = {
  signRequest,
  buildText2ImageRequest,
  buildImage2ImageRequest,
  SERVICE,
  REGION,
  VERSION
};