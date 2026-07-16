import { LightningElement, track, wire } from 'lwc';
import { NavigationMixin, CurrentPageReference } from 'lightning/navigation';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import getCaseCustomerOptions from '@salesforce/apex/PartnerPortalCaseController.getCaseCustomerOptions';
import getCaseServerOptions from '@salesforce/apex/PartnerPortalCaseController.getCaseServerOptions';
import createPortalCase from '@salesforce/apex/PartnerPortalCaseController.createPortalCase';
import uploadFilesToCase from '@salesforce/apex/PartnerPortalCaseController.uploadFilesToCase';
import getEndUserDashboardData from '@salesforce/apex/PartnerPortalDashboardController.getEndUserDashboardData';

export default class CreateCase extends NavigationMixin(LightningElement) {
    @track customerOptions = [];
    @track serverOptions = [];
    @track selectedFiles = [];

    @track customerId = '';
    @track serverId = '';
    @track title = '';
    @track category = '';
    @track priority = '';
    @track deviceSerial = '';
    @track description = '';

    @track isSaving = false;
    @track isEndUser = false;

    @track titleError = false;
    @track categoryError = false;
    @track priorityError = false;
    @track descriptionError = false;
    @track customerError = false;
    @track serverError = false;

    @track showCustomToast = false;
    @track customToastTitle = '';
    @track customToastMessage = '';
    @track customToastVariant = 'success';

    get customToastClass() {
        return `custom-toast toast-${this.customToastVariant}`;
    }

    get customToastIcon() {
        if (this.customToastVariant === 'success') return 'utility:success';
        if (this.customToastVariant === 'error') return 'utility:error';
        if (this.customToastVariant === 'warning') return 'utility:warning';
        return 'utility:info';
    }

    showToast(title, message, variant = 'success') {
        this.dispatchEvent(new ShowToastEvent({
            title: title,
            message: message,
            variant: variant
        }));

        this.customToastTitle = title;
        this.customToastMessage = message;
        this.customToastVariant = variant;
        this.showCustomToast = true;
    }

    closeCustomToast() {
        this.showCustomToast = false;
    }

    get titleInputClass() {
        return this.isEndUser
            ? `eu-form-input ${this.titleError ? 'has-error' : ''}`
            : `custom-input ${this.titleError ? 'has-error' : ''}`;
    }

    get descriptionInputClass() {
        return this.isEndUser
            ? `eu-form-textarea ${this.descriptionError ? 'has-error' : ''}`
            : `custom-textarea ${this.descriptionError ? 'has-error' : ''}`;
    }

    categoryOptions = [
        { label: 'Technical Issue', value: 'Technical Issue' },
        { label: 'License Related', value: 'License Related' },
        { label: 'Billing', value: 'Billing' },
        { label: 'Feature Request', value: 'Feature Request' },
        { label: 'General Inquiry', value: 'General' }
    ];

    priorityOptions = [
        { label: 'Low', value: 'Low' },
        { label: 'Medium', value: 'Medium' },
        { label: 'High', value: 'High' }
    ];

    @wire(getEndUserDashboardData)
    wiredEndUserData({ error, data }) {
        if (data) {
            this.isEndUser = data.isEndUser;
            // Populate server options for end users
            if (data.isEndUser && data.servers && data.servers.length > 0) {
                this.serverOptions = data.servers.map(server => ({
                    label: server.name,
                    value: server.id
                }));
            }
        } else if (error) {
            console.error('Error loading end user info:', error);
        }
    }
    
    passedCustomerId = '';
    passedDeviceSerial = '';
    passedAssignedToName = '';

    @track assignedToName = '';

    @wire(CurrentPageReference)
    getStateParameters(pageRef) {
        if (pageRef && pageRef.state) {
            this.passedCustomerId = pageRef.state.c__customerId || '';
            this.customerId = this.passedCustomerId;
            this.passedDeviceSerial = pageRef.state.c__deviceSerial || '';
            this.passedAssignedToName = pageRef.state.c__assignedToName || '';
            if (this.passedCustomerId) {
                this.customerId = this.passedCustomerId;
                this.loadServers();
            }
            if (this.passedDeviceSerial) {
                this.deviceSerial = this.passedDeviceSerial;
            }
            if (this.passedAssignedToName) {
                this.assignedToName = this.passedAssignedToName;
            }
        }
    }

    @wire(getCaseCustomerOptions)
    wiredCustomers({ error, data }) {
        if (data) {
            this.customerOptions = Array.isArray(data) ? data.slice() : [];

            // If a passedCustomerId exists but is not present in the fetched options,
            // add an option using the passedAssignedToName (fallback to id as label).
            if (this.passedCustomerId) {
                const exists = this.customerOptions.some(opt => String(opt.value) === String(this.passedCustomerId));
                if (!exists) {
                    const label = this.passedAssignedToName || this.passedCustomerId;
                    // prepend so it appears as a sensible default
                    this.customerOptions.unshift({ label: label, value: this.passedCustomerId });
                }
                this.customerId = this.passedCustomerId;
            } else if (this.customerOptions.length > 0) {
                this.customerId = this.customerOptions[0].value;
            }

            if (this.customerId) {
                this.loadServers();
            }
        } else if (error) {
            console.error('Error fetching customers:', error);
        }
    }

    loadServers() {
        getCaseServerOptions({ accountId: this.customerId })
            .then(data => {
                this.serverOptions = data;
            })
            .catch(error => {
                console.error('Error fetching servers:', error);
            });
    }

    handleCustomerChange(event) {
        this.customerId = event.detail.value;
        this.customerError = !this.customerId;
        this.serverId = '';
        this.serverError = false;
        this.loadServers();
    }

    handleServerChange(event) {
        this.serverId = event.detail.value;
        if (this.serverId) {
            this.serverError = false;
        }
    }

    handleTitleChange(event) {
        this.title = event.target.value;
        if (this.title) {
            this.titleError = false;
        }
    }

    handleCategoryChange(event) {
        this.category = event.detail.value;
        if (this.category) {
            this.categoryError = false;
        }
    }

    handlePriorityChange(event) {
        this.priority = event.detail.value;
        if (this.priority) {
            this.priorityError = false;
        }
    }

    handleSerialChange(event) {
        this.deviceSerial = event.target.value;
    }

    handleDescriptionChange(event) {
        this.description = event.target.value;
        if (this.description) {
            this.descriptionError = false;
        }
    }

    handleCancel() {
        this.navigateBack();
    }

    navigateBack() {
        this[NavigationMixin.Navigate]({
            type: 'comm__namedPage',
            attributes: {
                name: 'Case_Management__c'
            }
        });
    }

    handleSubmit() {
        this.titleError = !this.title;
        this.categoryError = !this.category;
        this.priorityError = !this.priority;
        this.serverError = !this.serverId;
        if (this.isEndUser) {
            this.descriptionError = !this.description;
            this.customerError = false;
        } else {
            this.customerError = !this.customerId;
            this.descriptionError = false;
        }

        const hasAnyError = this.titleError || this.categoryError || this.priorityError || this.descriptionError || this.customerError || this.serverError;
        if (hasAnyError) {
            this.showToast('Required Fields Missing', 'Please fill in all the required fields (*).', 'error');
            return;
        }

        this.isSaving = true;

        const params = {
            customerId: this.isEndUser ? '' : this.customerId,
            serverId: this.serverId,
            title: this.title,
            category: this.category,
            priority: this.priority,
            deviceSerial: this.isEndUser ? '' : this.deviceSerial,
            description: this.description
        };

        createPortalCase(params)
            .then((caseId) => {
                if (this.selectedFiles && this.selectedFiles.length > 0) {
                    return uploadFilesToCase({ caseId: caseId, files: this.selectedFiles });
                }
                return Promise.resolve();
            })
            .then(() => {
                this.showToast('Success!', 'Support ticket submitted successfully.', 'success');
                try {
                    document.dispatchEvent(new CustomEvent('refreshnotifications'));
                } catch (e) {
                    console.warn('Could not dispatch refreshnotifications event:', e);
                }
                // eslint-disable-next-line @lwc/lwc/no-async-operation
                setTimeout(() => {
                    this.showCustomToast = false;
                    this.navigateBack();
                }, 2000);
            })
            .catch(error => {
                this.isSaving = false;
                console.error('Error submitting case:', error);
                this.showToast('Submission Failed', error.body ? error.body.message : 'An error occurred.', 'error');
            });
    }

    triggerFileSelect(event) {
        if (event.target.tagName === 'INPUT') {
            return;
        }
        const dropzone = event.currentTarget;
        const fileInput = dropzone.querySelector('input[type="file"]');
        if (fileInput) {
            fileInput.click();
        }
    }

    handleDragOver(event) {
        event.preventDefault();
        event.stopPropagation();
        event.dataTransfer.dropEffect = 'copy';
        const dropzone = event.currentTarget;
        if (!dropzone.classList.contains('drag-over')) {
            dropzone.classList.add('drag-over');
        }
    }

    handleDragEnter(event) {
        event.preventDefault();
        event.stopPropagation();
        const dropzone = event.currentTarget;
        if (!dropzone.classList.contains('drag-over')) {
            dropzone.classList.add('drag-over');
        }
    }

    handleDragLeave(event) {
        event.preventDefault();
        event.stopPropagation();
        const dropzone = event.currentTarget;
        dropzone.classList.remove('drag-over');
    }

    handleDrop(event) {
        event.preventDefault();
        event.stopPropagation();
        const dropzone = event.currentTarget;
        dropzone.classList.remove('drag-over');

        const files = event.dataTransfer.files;
        if (files && files.length > 0) {
            this.processFiles(files);
        }
    }

    handleFileChange(event) {
        const files = event.target.files;
        if (files && files.length > 0) {
            this.processFiles(files);
        }
    }

    processFiles(files) {
        for (let i = 0; i < files.length; i++) {
            const file = files[i];

            // Validate size (10MB)
            if (file.size > 10 * 1024 * 1024) {
                this.dispatchEvent(new ShowToastEvent({
                    title: 'File Too Large',
                    message: `${file.name} exceeds the 10MB limit.`,
                    variant: 'error'
                }));
                continue;
            }

            // Check if file already added
            if (this.selectedFiles.some(f => f.name === file.name)) {
                continue;
            }

            const friendlySize = this.formatBytes(file.size);

            this.readFileAsBase64(file)
                .then(base64Data => {
                    this.selectedFiles.push({
                        name: file.name,
                        friendlySize: friendlySize,
                        base64Data: base64Data
                    });
                    this.selectedFiles = [...this.selectedFiles];
                })
                .catch(error => {
                    console.error('Error reading file:', error);
                });
        }
    }

    readFileAsBase64(file) {
        return new Promise((resolve, reject) => {
            const reader = new FileReader();
            reader.onload = () => {
                const base64 = reader.result.split(',')[1];
                resolve(base64);
            };
            reader.onerror = error => reject(error);
            reader.readAsDataURL(file);
        });
    }

    formatBytes(bytes) {
        if (bytes === 0) return '0 Bytes';
        const k = 1024;
        const sizes = ['Bytes', 'KB', 'MB'];
        const i = Math.floor(Math.log(bytes) / Math.log(k));
        return parseFloat((bytes / Math.pow(k, i)).toFixed(2)) + ' ' + sizes[i];
    }

    handleRemoveFile(event) {
        event.stopPropagation();
        const fileName = event.target.dataset.name;
        this.selectedFiles = this.selectedFiles.filter(f => f.name !== fileName);
    }
}