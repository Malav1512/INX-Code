import { LightningElement, track, wire } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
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
        } else if (error) {
            console.error('Error loading end user info:', error);
        }
    }

    @wire(getCaseCustomerOptions)
    wiredCustomers({ error, data }) {
        if (data) {
            this.customerOptions = data;
            if (data.length > 0) {
                this.customerId = data[0].value;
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
        this.loadServers();
    }

    handleServerChange(event) {
        this.serverId = event.detail.value;
    }

    handleTitleChange(event) {
        this.title = event.target.value;
    }

    handleCategoryChange(event) {
        this.category = event.detail.value;
    }

    handlePriorityChange(event) {
        this.priority = event.detail.value;
    }

    handleSerialChange(event) {
        this.deviceSerial = event.target.value;
    }

    handleDescriptionChange(event) {
        this.description = event.target.value;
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
        if (this.isEndUser) {
            if (!this.title || !this.category || !this.priority || !this.description) {
                this.dispatchEvent(new ShowToastEvent({
                    title: 'Required Fields Missing',
                    message: 'Please fill in all the required fields (*).',
                    variant: 'error'
                }));
                return;
            }
        } else {
            if (!this.customerId || !this.title || !this.category || !this.priority) {
                this.dispatchEvent(new ShowToastEvent({
                    title: 'Required Fields Missing',
                    message: 'Please fill in all the required fields (*).',
                    variant: 'error'
                }));
                return;
            }
        }

        this.isSaving = true;

        const params = {
            customerId: this.isEndUser ? '' : this.customerId,
            serverId: this.isEndUser ? '' : this.serverId,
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
            this.dispatchEvent(new ShowToastEvent({
                title: 'Success!',
                message: 'Support ticket submitted successfully.',
                variant: 'success'
            }));
            try {
                document.dispatchEvent(new CustomEvent('refreshnotifications'));
            } catch (e) {
                console.warn('Could not dispatch refreshnotifications event:', e);
            }
            this.navigateBack();
        })
        .catch(error => {
            this.isSaving = false;
            console.error('Error submitting case:', error);
            this.dispatchEvent(new ShowToastEvent({
                title: 'Submission Failed',
                message: error.body ? error.body.message : 'An error occurred.',
                variant: 'error'
            }));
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
