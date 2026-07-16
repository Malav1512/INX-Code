import { LightningElement, api, track } from 'lwc';
import saveFeedback from '@salesforce/apex/PartnerPortalCaseController.saveFeedback';
import getFeedback from '@salesforce/apex/PartnerPortalCaseController.getFeedback';
import dismissFeedback from '@salesforce/apex/PartnerPortalCaseController.dismissFeedback';

export default class CaseFeedback extends LightningElement {
    _caseNumber = '';
    _isInline = false;
    _lastLoadedCaseNumber = '';

    @api
    get caseNumber() {
        return this._caseNumber;
    }
    set caseNumber(value) {
        this._caseNumber = value;
        if (value) {
            this.loadExistingFeedback();
        }
    }

    @api
    get isInline() {
        return this._isInline;
    }
    set isInline(value) {
        this._isInline = value === true || value === 'true';
        this.toggleInlineClass();
    }

    toggleInlineClass() {
        if (this._isInline) {
            this.classList.add('is-inline');
        } else {
            this.classList.remove('is-inline');
        }
    }
    @track isSubmitted = false;
    @track comment = '';
    @track errorMessage = '';
    @track isAlreadySubmitted = false;
    @track isLoading = true;
    @track agentName = '';

    get backdropClass() {
        return this.isInline ? 'inline-backdrop-wrapper' : 'modal-backdrop';
    }

    get containerClass() {
        return this.isInline ? 'inline-container' : 'feedback-modal-container';
    }

    get cardClass() {
        return this.isInline ? 'feedback-card inline-card' : 'feedback-card';
    }

    @track categories = [
        {
            key: 'technical',
            label: 'How would you rate the technical expertise of the representative?',
            rating: 0,
            stars: [
                { id: 1, class: 'star-item' },
                { id: 2, class: 'star-item' },
                { id: 3, class: 'star-item' },
                { id: 4, class: 'star-item' },
                { id: 5, class: 'star-item' }
            ]
        },
        {
            key: 'communication',
            label: 'How would you rate the communication skills of the representative?',
            rating: 0,
            stars: [
                { id: 1, class: 'star-item' },
                { id: 2, class: 'star-item' },
                { id: 3, class: 'star-item' },
                { id: 4, class: 'star-item' },
                { id: 5, class: 'star-item' }
            ]
        },
        {
            key: 'speed',
            label: 'How would you rate the speed at which your issue was addressed?',
            rating: 0,
            stars: [
                { id: 1, class: 'star-item' },
                { id: 2, class: 'star-item' },
                { id: 3, class: 'star-item' },
                { id: 4, class: 'star-item' },
                { id: 5, class: 'star-item' }
            ]
        },
        {
            key: 'overall',
            label: 'Rate your overall Experience:',
            rating: 0,
            stars: [
                { id: 1, class: 'star-item' },
                { id: 2, class: 'star-item' },
                { id: 3, class: 'star-item' },
                { id: 4, class: 'star-item' },
                { id: 5, class: 'star-item' }
            ]
        }
    ];

    get modalTitle() {
        return this.isAlreadySubmitted ? 'Submitted Feedback' : 'How was your experience?';
    }

    get starsRowClass() {
        return this.isAlreadySubmitted ? 'stars-row read-only' : 'stars-row';
    }

    get showCommentBox() {
        if (!this.isAlreadySubmitted) {
            return true;
        }
        return this.comment && this.comment.trim() !== '';
    }

    connectedCallback() {
        this.loadExistingFeedback();
        this.toggleInlineClass();
    }

    loadExistingFeedback() {
        if (!this.caseNumber || this._lastLoadedCaseNumber === this.caseNumber) {
            return;
        }
        this._lastLoadedCaseNumber = this.caseNumber;
        if (this.caseNumber === 'CASE-001') {
            this.isLoading = false;
            return;
        }
        this.isLoading = true;
        getFeedback({ caseNumber: this.caseNumber })
            .then(result => {
                if (result) {
                    this.agentName = result.agentName || '';
                    if (result.exists) {
                        this.comment = result.comments || '';
                        this.isAlreadySubmitted = true;
                        
                        // Map ratings back to category stars
                        this.categories = this.categories.map(category => {
                            let score = 0;
                            if (category.key === 'technical') score = result.technical;
                            else if (category.key === 'communication') score = result.communication;
                            else if (category.key === 'speed') score = result.speed;
                            else if (category.key === 'overall') score = result.overall;

                            return {
                                ...category,
                                rating: score,
                                stars: category.stars.map(star => ({
                                    ...star,
                                    class: star.id <= score ? 'star-item active' : 'star-item'
                                }))
                            };
                        });
                    }
                }
            })
            .catch(error => {
                console.error('Error loading existing feedback:', error);
            })
            .finally(() => {
                this.isLoading = false;
            });
    }

    handleRatingClick(event) {
        if (this.isAlreadySubmitted) {
            return;
        }
        const categoryKey = event.currentTarget.dataset.category;
        const starId = parseInt(event.currentTarget.dataset.starId, 10);
        this.errorMessage = '';

        this.categories = this.categories.map(category => {
            if (category.key === categoryKey) {
                return {
                    ...category,
                    rating: starId,
                    stars: category.stars.map(star => ({
                        ...star,
                        class: star.id <= starId ? 'star-item active' : 'star-item'
                    }))
                };
            }
            return category;
        });
    }

    handleMouseEnter(event) {
        if (this.isAlreadySubmitted) {
            return;
        }
        const categoryKey = event.currentTarget.dataset.category;
        const starId = parseInt(event.currentTarget.dataset.starId, 10);

        this.categories = this.categories.map(category => {
            if (category.key === categoryKey) {
                return {
                    ...category,
                    stars: category.stars.map(star => ({
                        ...star,
                        class: star.id <= starId ? 'star-item hover-active' : 'star-item'
                    }))
                };
            }
            return category;
        });
    }

    handleMouseLeave() {
        if (this.isAlreadySubmitted) {
            return;
        }
        // Restore classes based on selected rating
        this.categories = this.categories.map(category => {
            return {
                ...category,
                stars: category.stars.map(star => ({
                    ...star,
                    class: star.id <= category.rating ? 'star-item active' : 'star-item'
                }))
            };
        });
    }

    handleCommentChange(event) {
        this.comment = event.target.value;
    }

    handleClose() {
        this.dispatchEvent(new CustomEvent('close'));
    }

    handleDismiss() {
        this.isLoading = true;
        dismissFeedback({ caseNumber: this.caseNumber })
            .then(() => {
                this.dispatchEvent(new CustomEvent('close'));
            })
            .catch(error => {
                console.error('Error dismissing feedback:', error);
                this.dispatchEvent(new CustomEvent('close'));
            })
            .finally(() => {
                this.isLoading = false;
            });
    }

    handleSubmit() {
        if (this.isAlreadySubmitted) {
            return;
        }

        // Validation: make sure all rating categories have at least some rating
        const unrated = this.categories.some(cat => cat.rating === 0);
        if (unrated) {
            this.errorMessage = 'Please provide a rating for all categories before submitting.';
            return;
        }

        const ratingsMap = {};
        this.categories.forEach(cat => {
            ratingsMap[cat.key] = cat.rating;
        });

        this.isLoading = true;
        saveFeedback({
            caseNumber: this.caseNumber,
            technical: ratingsMap['technical'],
            communication: ratingsMap['communication'],
            speed: ratingsMap['speed'],
            overall: ratingsMap['overall'],
            comments: this.comment
        })
        .then(() => {
            this.errorMessage = '';
            if (!this.isInline) {
                this.isSubmitted = true;
            }
            this._lastLoadedCaseNumber = ''; // Force loadExistingFeedback to reload
            this.loadExistingFeedback();
            // Automatically close the modal upon submission
            this.dispatchEvent(new CustomEvent('close'));
        })
        .catch(error => {
            console.error('Error submitting feedback:', error);
            this.errorMessage = 'Failed to submit feedback: ' + (error.body ? error.body.message : error.message);
            this.isLoading = false;
        });
    }
}