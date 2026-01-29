const path = require('path');

const nextConfig = {
    reactStrictMode: true,
    output: 'standalone',
    turbo: {
        root: __dirname,
    },
};

module.exports = nextConfig;
