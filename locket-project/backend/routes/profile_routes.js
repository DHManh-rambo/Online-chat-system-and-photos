const express = require('express');
const { verifyToken } = require('../middlewares/auth_middleware.js');
const profileController = require('../controllers/profile_controller.js');

const router = express.Router();

router.get('/', verifyToken, profileController.getMany);

module.exports = router;