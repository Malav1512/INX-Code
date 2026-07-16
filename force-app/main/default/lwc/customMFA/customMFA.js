import { LightningElement, track, wire } from 'lwc';
import { NavigationMixin, CurrentPageReference } from 'lightning/navigation';
import { loadScript } from 'lightning/platformResourceLoader';
import particlesjs from '@salesforce/resourceUrl/particlesjs';
import INV_LOGO_LOGIN from '@salesforce/resourceUrl/invLogoLogin';
import sendOTP from '@salesforce/apex/CustomLoginController.sendOTP';
import verifyOTP from '@salesforce/apex/CustomLoginController.verifyOTP';

export default class CustomMFA extends NavigationMixin(LightningElement) {
    @track otpCode = '';
    @track errorMessage = '';
    @track successMessage = '';
    @track isVerifying = false;
    @track isSendingOtp = false;
    @track cooldownSeconds = 0;

    isParticlesInitialized = false;
    cooldownInterval;
    startUrl = '/';
    isBuilder = false;
    hasSentOtpOnLoad = false;

    @wire(CurrentPageReference)
    setCurrentPageReference(currentPageReference) {
        if (currentPageReference && currentPageReference.state) {
            const app = currentPageReference.state.app;
            this.isBuilder = (app === 'commeditor');
        }
        this.triggerInitialOtp();
    }

    get checkIsBuilder() {
        return this.isBuilder || 
               window.location.hostname.includes('live-preview') || 
               window.location.hostname.includes('commeditor') ||
               window.location.href.includes('commeditor');
    }

    triggerInitialOtp() {
        if (!this.checkIsBuilder && !this.hasSentOtpOnLoad) {
            this.hasSentOtpOnLoad = true;
            this.handleSendOtp(true);
        }
    }

    connectedCallback() {
        // Parse startURL query parameter
        try {
            const urlParams = new URLSearchParams(window.location.search);
            const rawStartUrl = urlParams.get('startURL');
            if (rawStartUrl) {
                this.startUrl = decodeURIComponent(rawStartUrl);
            }
        } catch (e) {
            console.error('Error parsing startURL:', e);
        }

        // Send OTP on initial load (safely guarded)
        this.triggerInitialOtp();
    }

    renderedCallback() {
        if (this.checkIsBuilder) {
            return;
        }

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

    disconnectedCallback() {
        if (this.cooldownInterval) {
            clearInterval(this.cooldownInterval);
        }
    }

    get logoUrl() {
        return INV_LOGO_LOGIN;
    }

    handleOtpChange(event) {
        // Allow only digits and limit to 6 characters
        const value = event.target.value.replace(/[^0-9]/g, '');
        this.otpCode = value.substring(0, 6);
        this.errorMessage = '';
    }

    handleVerify() {
        if (this.otpCode.length !== 6) {
            this.errorMessage = 'Please enter a valid 6-digit verification code.';
            return;
        }

        this.isVerifying = true;
        this.errorMessage = '';
        this.successMessage = '';

        verifyOTP({ code: this.otpCode })
            .then((result) => {
                if (result) {
                    // Redirect to startUrl
                    window.location.href = this.startUrl;
                } else {
                    this.errorMessage = 'Invalid verification code. Please try again.';
                    this.isVerifying = false;
                }
            })
            .catch((error) => {
                this.isVerifying = false;
                let message = 'An error occurred during verification.';
                if (error && error.body && error.body.message) {
                    message = error.body.message;
                } else if (error && error.message) {
                    message = error.message;
                }
                if (message.includes('Guest') || message.includes('Access denied')) {
                    const basePath = window.location.pathname.substring(0, window.location.pathname.indexOf('/s/'));
                    window.location.replace(`${basePath}/login`);
                    return;
                }
                this.errorMessage = message;
                console.error('Verification error:', error);
            });
    }

    handleResend() {
        this.handleSendOtp(false);
    }

    handleSendOtp(isInitialLoad) {
        this.isSendingOtp = true;
        this.errorMessage = '';
        if (!isInitialLoad) {
            this.successMessage = '';
        }

        sendOTP()
            .then((result) => {
                this.isSendingOtp = false;
                if (result) {
                    console.log('%c[DEBUG] Sandbox MFA Code: ' + result, 'color: #3b82f6; font-weight: bold; font-size: 16px; padding: 4px; border: 1px solid #3b82f6; border-radius: 4px;');
                }
                if (!isInitialLoad) {
                    this.successMessage = 'Verification code has been resent to your email.';
                }
                this.startCooldown();
            })
            .catch((error) => {
                this.isSendingOtp = false;
                let message = 'Failed to send verification code. Please try again.';
                if (error && error.body && error.body.message) {
                    message = error.body.message;
                } else if (error && error.message) {
                    message = error.message;
                }
                if (message.includes('Guest') || message.includes('Access denied')) {
                    const basePath = window.location.pathname.substring(0, window.location.pathname.indexOf('/s/'));
                    window.location.replace(`${basePath}/login`);
                    return;
                }
                this.errorMessage = message;
                console.error('Error sending OTP:', error);
            });
    }

    startCooldown() {
        this.cooldownSeconds = 60;
        if (this.cooldownInterval) {
            clearInterval(this.cooldownInterval);
        }
        this.cooldownInterval = setInterval(() => {
            this.cooldownSeconds--;
            if (this.cooldownSeconds <= 0) {
                clearInterval(this.cooldownInterval);
                this.cooldownSeconds = 0;
            }
        }, 1000);
    }

    handleBackToLogin(event) {
        if (event) {
            event.preventDefault();
        }
        // Force logout to clear active Salesforce session
        const basePath = window.location.pathname.substring(0, window.location.pathname.indexOf('/s/'));
        const logoutUrl = `${basePath}/secur/logout.jsp?retUrl=${encodeURIComponent('/login')}`;
        window.location.replace(logoutUrl);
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
}