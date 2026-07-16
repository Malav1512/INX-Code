import { LightningElement, track } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import { loadScript } from 'lightning/platformResourceLoader';
import particlesjs from '@salesforce/resourceUrl/particlesjs';
import INV_LOGO_LOGIN from '@salesforce/resourceUrl/invLogoLogin';
import login from '@salesforce/apex/CustomLoginController.login';
import forgotPassword from '@salesforce/apex/CustomLoginController.forgotPassword';

export default class CustomLogin extends NavigationMixin(LightningElement) {
    @track username = '';
    @track password = '';
    @track errorMessage = '';
    @track isPasswordVisible = false;

    // Forgot Password Properties
    @track isForgotPasswordView = false;
    @track forgotPasswordEmail = '';
    @track isResetLinkSent = false;
    @track forgotPasswordError = '';
    @track isSendingReset = false;

    isParticlesInitialized = false;

    renderedCallback() {
        if (this.isParticlesInitialized) {
            return;
        }
        this.isParticlesInitialized = true;

        loadScript(this, particlesjs)
            .then(() => {
                this.initializeParticles();
            })
            .catch((error) => {
                console.error('Error loading particles.js:', error);
            });
    }

    initializeParticles() {
        const container = this.template.querySelector('.particles-container');
        if (container && window.particlesJS) {
            window.particlesJS(container, {
                "particles": {
                    "number": {
                        "value": 6,
                        "density": {
                            "enable": true,
                            "value_area": 800
                        }
                    },
                    "color": {
                        "value": "#845410"
                    },
                    "shape": {
                        "type": "edge",
                        "stroke": {
                            "width": 0,
                            "color": "#000"
                        },
                        "polygon": {
                            "nb_sides": 6
                        }
                    },
                    "opacity": {
                        "value": 0.3,
                        "random": true,
                        "anim": {
                            "enable": false,
                            "speed": 1,
                            "opacity_min": 0.1,
                            "sync": false
                        }
                    },
                    "size": {
                        "value": 100,
                        "random": false,
                        "anim": {
                            "enable": true,
                            "speed": 10,
                            "size_min": 40,
                            "sync": false
                        }
                    },
                    "line_linked": {
                        "enable": false,
                        "distance": 304.6482915644493,
                        "color": "#ffffff",
                        "opacity": 0.8738595731717099,
                        "width": 0
                    },
                    "move": {
                        "enable": true,
                        "speed": 4.810236182596568,
                        "direction": "none",
                        "random": true,
                        "straight": false,
                        "out_mode": "bounce",
                        "bounce": false,
                        "attract": {
                            "enable": false,
                            "rotateX": 3367.1653278175977,
                            "rotateY": 4008.530152163807
                        }
                    }
                },
                "interactivity": {
                    "detect_on": "canvas",
                    "events": {
                        "onhover": {
                            "enable": false,
                            "mode": "grab"
                        },
                        "onclick": {
                            "enable": false,
                            "mode": "push"
                        },
                        "resize": true
                    },
                    "modes": {
                        "grab": {
                            "distance": 400,
                            "line_linked": {
                                "opacity": 1
                            }
                        },
                        "bubble": {
                            "distance": 400,
                            "size": 40,
                            "duration": 2,
                            "opacity": 8,
                            "speed": 3
                        },
                        "repulse": {
                            "distance": 200,
                            "duration": 0.4
                        },
                        "push": {
                            "particles_nb": 4
                        },
                        "remove": {
                            "particles_nb": 2
                        }
                    }
                },
                "retina_detect": false
            });
        }
    }

    get passwordInputType() {
        return this.isPasswordVisible ? 'text' : 'password';
    }

    get passwordIconName() {
        return this.isPasswordVisible ? 'utility:hide' : 'utility:preview';
    }

    get logoUrl() {
        return INV_LOGO_LOGIN;
    }

    togglePasswordVisibility() {
        this.isPasswordVisible = !this.isPasswordVisible;
    }

    handleUsernameChange(event) {
        this.username = event.target.value;
        this.errorMessage = '';
    }

    handlePasswordChange(event) {
        this.password = event.target.value;
        this.errorMessage = '';
    }

    handleLogin() {
        if (this.username && this.password) {
            // Including the site prefix '/partner' ensures the redirect lands on the correct community home
            login({ username: this.username, password: this.password, startUrl: ' ' })
                .then((result) => {
                    if (result) {
                        window.location.href = result;
                    } else {
                        this.errorMessage = 'Invalid email or password.';
                    }
                })
                .catch((error) => {
                    console.error('Login error:', error);
                    this.errorMessage = 'Invalid email or password.';
                });
        } else {
            this.errorMessage = 'Please enter both username and password.';
        }
    }

    // Forgot Password Handlers
    handleForgotPasswordClick() {
        this.isForgotPasswordView = true;
        this.forgotPasswordEmail = '';
        this.isResetLinkSent = false;
        this.forgotPasswordError = '';
        this.errorMessage = '';
    }

    handleBackToLogin() {
        this.isForgotPasswordView = false;
        this.forgotPasswordEmail = '';
        this.isResetLinkSent = false;
        this.forgotPasswordError = '';
        this.errorMessage = '';
    }

    handleForgotEmailChange(event) {
        this.forgotPasswordEmail = event.target.value;
        this.forgotPasswordError = '';
    }

    handleSendResetLink() {
        if (!this.forgotPasswordEmail) {
            this.forgotPasswordError = 'Please enter your email address.';
            return;
        }

        this.isSendingReset = true;
        this.forgotPasswordError = '';

        forgotPassword({ username: this.forgotPasswordEmail })
            .then(() => {
                this.isResetLinkSent = true;
                this.isSendingReset = false;
            })
            .catch((error) => {
                this.isSendingReset = false;
                this.forgotPasswordError = error.body ? error.body.message : 'An error occurred. Please try again.';
                console.error('Forgot password error:', error);
            });
    }

    handleBackToHome(event) {
        if (event) {
            event.preventDefault();
        }
        this[NavigationMixin.Navigate]({
            type: 'comm__namedPage',
            attributes: {
                name: 'Home'
            }
        });
    }
}