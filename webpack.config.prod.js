/**
 * OPTIMIZED Webpack Configuration for Production
 * 
 * Improvements over webpack.config.js:
 * - Tree shaking for dead code elimination
 * - Aggressive code splitting
 * - Brotli and Gzip compression
 * - Minification optimizations
 * - Module concatenation
 */

import path from 'path';
import {fileURLToPath} from 'url';
import CompressionPlugin from 'compression-webpack-plugin';
import TerserPlugin from 'terser-webpack-plugin';

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);

export default {
  mode: 'production',
  entry: './web/public/elm-setup.js',
  output: {
    path: path.resolve(__dirname, 'web/public'),
    filename: '[name].[contenthash:8].js',
    chunkFilename: '[name].[contenthash:8].chunk.js',
    publicPath: '/public/',
    clean: true,  // Clean output directory before build
  },
  
  // Enable aggressive tree shaking
  optimization: {
    usedExports: true,
    sideEffects: false,
    moduleIds: 'deterministic',
    runtimeChunk: 'single',
    
    // Code splitting for better caching
    splitChunks: {
      chunks: 'all',
      maxInitialRequests: 25,
      minSize: 20000,
      cacheGroups: {
        // Vendor libraries
        vendor: {
          test: /[\\/]node_modules[\\/]/,
          name: 'vendors',
          chunks: 'all',
          priority: 10,
          reuseExistingChunk: true,
        },
        // Elm runtime
        elm: {
          test: /[\\/]elm\.min\.js/,
          name: 'elm-runtime',
          chunks: 'all',
          priority: 20,
        },
        // D3 and graph visualization
        d3: {
          test: /[\\/]d3|graphviz/,
          name: 'visualization',
          chunks: 'all',
          priority: 5,
        },
      },
    },
    
    // Advanced minification
    minimize: true,
    minimizer: [
      new TerserPlugin({
        terserOptions: {
          compress: {
            drop_console: true,  // Remove console.* calls
            drop_debugger: true,
            pure_funcs: [
              'F2', 'F3', 'F4', 'F5', 'F6', 'F7', 'F8', 'F9',
              'A2', 'A3', 'A4', 'A5', 'A6', 'A7', 'A8', 'A9'
            ],
            pure_getters: true,
            keep_fargs: false,
            unsafe_comps: true,
            unsafe: true,
          },
          mangle: {
            safari10: true,
          },
          format: {
            comments: false,
          },
        },
        extractComments: false,
        parallel: true,  // Use multiple cores
      }),
    ],
  },
  
  module: {
    rules: [
      {
        test: /\.m?js$/,
        exclude: /node_modules/,
        use: {
          loader: 'babel-loader',
          options: {
            presets: [
              ['@babel/preset-env', {
                targets: {
                  browsers: ['> 1%', 'last 2 versions', 'not dead'],
                },
                modules: false,  // Let webpack handle modules
                useBuiltIns: 'usage',
                corejs: 3,
              }],
            ],
            plugins: ['@babel/plugin-syntax-dynamic-import'],
          },
        },
      },
    ],
  },
  
  plugins: [
    // Brotli compression (best compression ratio)
    new CompressionPlugin({
      filename: '[path][base].br',
      algorithm: 'brotliCompress',
      test: /\.(js|css|html|svg|json)$/,
      compressionOptions: {
        params: {
          [CompressionPlugin.COMPRESSION_LEVEL]: 11,  // Max compression
        },
      },
      threshold: 1024,  // Only compress files > 1KB
      minRatio: 0.8,
      deleteOriginalAssets: false,
    }),
    
    // Gzip compression (fallback for older browsers)
    new CompressionPlugin({
      filename: '[path][base].gz',
      algorithm: 'gzip',
      test: /\.(js|css|html|svg|json)$/,
      compressionOptions: {
        level: 9,  // Max compression
      },
      threshold: 1024,
      minRatio: 0.8,
      deleteOriginalAssets: false,
    }),
  ],
  
  // Performance budgets
  performance: {
    maxAssetSize: 250000,  // 250KB
    maxEntrypointSize: 500000,  // 500KB
    hints: 'warning',
  },
  
  // Stats output
  stats: {
    assets: true,
    chunks: true,
    modules: true,
    warnings: true,
    errors: true,
    errorDetails: true,
  },
};
