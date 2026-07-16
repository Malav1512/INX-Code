import { LightningElement, api } from 'lwc';

export default class SubmitToCEOAction extends LightningElement {
    @api recordId;
    @api isBackToEngineering = false;

    comment = '';

    handleCommentChange(event) {
        this.comment = event.detail.value;
    }

    handleCancel() {
        this.dispatchEvent(new CustomEvent('close'));
    }

    handleSubmit() {
        const trimmedComment = this.comment ? this.comment.trim() : '';
        console.log('Back to engineering commen t status'+this.isBackToEngineering);
        console.log('Back to engineering trimmedComment'+trimmedComment);
        console.log('Back to engineering this.comment'+this.comment);

        // Optional: You can enforce mandatory comment only when back from CEO
        //if (this.isBackToEngineering && !trimmedComment) {
        // if (trimmedComment == '') {
        //     this.dispatchEvent(new CustomEvent('error', {
        //         detail: { message: 'Comment is mandatory when resubmitting after CEO feedback.' }
        //     }));
        //     return;
        // }

        // Send comment + submit signal to parent
        this.dispatchEvent(new CustomEvent('submit', {
            detail: { 
                comment: trimmedComment 
            }
        }));
    }
}